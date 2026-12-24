import test from "node:test"
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import vm from "node:vm"

const script = readFileSync(new URL("../../SafariExtension/lookup.js", import.meta.url), "utf8")

function page() {
    const listeners = {}
    const messages = []
    let task
    const owner = { nodeType: 1, closest: () => null }
    const range = { commonAncestorContainer: owner, getBoundingClientRect: () => ({ width: 50, height: 20, top: 60, bottom: 80 }) }
    const selection = { rangeCount: 1, getRangeAt: () => range, toString: () => "jellyfish" }
    const addEventListener = (name, fn) => { listeners[name] = fn }
    vm.runInNewContext(script, {
        window: { addEventListener, getSelection: () => selection },
        document: { addEventListener }, innerHeight: 640,
        setTimeout: callback => { task = callback }, clearTimeout: () => { task = null },
        browser: { runtime: { onMessage: { addListener: fn => { listeners.status = fn } }, sendMessage: message => {
            messages.push(message.text)
            return new Promise(() => {})
        } } }
    })
    return { listeners, messages, selection, owner, flush: () => { task?.() } }
}

test("selection remains available after Safari adjusts scroll position", () => {
    const p = page()
    p.listeners.selectionchange()
    p.listeners.scroll()
    p.flush()
    assert.deepEqual(p.messages, ["jellyfish"])
})

test("touch end recovers missed selection events and only sends the final word", () => {
    const p = page()
    p.listeners.touchend({ isTrusted: true })
    p.flush()
    assert.deepEqual(p.messages, ["jellyfish"])
    p.listeners.selectionchange()
    p.selection.toString = () => "ocean"
    p.listeners.touchend({ isTrusted: true })
    p.flush()
    assert.deepEqual(p.messages, ["jellyfish", "ocean"])
})

test("editable text and collapsed selections never trigger lookups", () => {
    const p = page()
    p.owner.isContentEditable = true
    p.listeners.touchend({ isTrusted: true })
    p.flush()
    p.owner.isContentEditable = false
    p.selection.isCollapsed = true
    p.listeners.selectionchange()
    p.flush()
    assert.deepEqual(p.messages, [])
})

test("page status check does not send selected text", async () => {
    const p = page()
    const status = await p.listeners.status({ action: "checkPage" })
    assert.equal(status.ready, true)
    assert.deepEqual(p.messages, [])
})
