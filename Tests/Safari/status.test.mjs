import test from "node:test"
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import vm from "node:vm"

const script = readFileSync(new URL("../../SafariExtension/status.js", import.meta.url), "utf8")

async function status(connected, available) {
    const labels = { "#page": {}, "#dictionary": {}, "#check": {} }
    const context = {
        document: { querySelector: key => labels[key] },
        browser: {
            tabs: {
                query: async () => [{ id: 17 }],
                sendMessage: async () => {
                    if (!connected) throw Error("missing listener")
                    return { ready: true }
                }
            },
            runtime: { sendNativeMessage: async () => ({ entries: available ? [{}] : [] }) }
        },
        setTimeout: () => {}
    }
    await vm.runInNewContext(script, context)
    assert.equal(labels["#check"].disabled, false)
    return [labels["#page"].textContent, labels["#dictionary"].textContent]
}

test("missing site access is distinct from a broken dictionary", async () => {
    const [page, dictionary] = await status(false, true)
    assert.match(page, /Chưa kết nối/)
    assert.match(dictionary, /hoạt động/)
    const [ready, unavailable] = await status(true, false)
    assert.match(ready, /Đã kết nối/)
    assert.match(unavailable, /Không mở được/)
})
