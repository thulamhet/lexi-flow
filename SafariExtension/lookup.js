(() => {
    let popup, timer, revision = 0
    const close = () => {
        clearTimeout(timer)
        revision++
        popup?.remove()
        popup = null
    }

    function element(parent, tag, text) {
        const node = document.createElement(tag)
        node.textContent = text
        parent.append(node)
        return node
    }

    function button(parent, label, action) {
        const control = element(parent, "button", label)
        control.type = "button"
        control.onclick = event => {
            if (event.isTrusted) action(control)
        }
        return control
    }

    function show(text, rect, entries) {
        const host = document.createElement("div")
        popup = host
        const root = host.attachShadow({ mode: "closed" })
        element(root, "style", `
            :host { all: initial !important; position: fixed !important; z-index: 2147483647 !important;
                left: var(--lf-x) !important; top: var(--lf-y) !important; width: min(330px, 94vw) !important; }
            section { font: 15px/1.4 system-ui; color: #152b39; background: #fff; border-radius: 18px;
                box-shadow: 0 5px 28px #001a3540; border: 1px solid #8197a544; padding: 10px 15px;
                max-height: 38vh; overflow: auto; overscroll-behavior: contain; overflow-wrap: anywhere;
                -webkit-user-select: none; user-select: none; }
            header { display: flex; align-items: center; gap: 8px; }
            strong { flex: 1; font-size: 19px; }
            button { background: none; font: inherit; color: #006c62; border: 0; padding: 8px 4px; min-height: 40px; }
            article button { display: block; text-align: left; border-top: 1px solid #8d9baa40; width: 100%; }
            button:disabled, small { color: #526779; }
            small { display: block; margin: 5px 0; }
            @media (prefers-color-scheme: dark) {
                section { background: #142936; color: white; }
                button { color: #76e5ce; }
                small, button:disabled { color: #c0d3de; }
            }
        `)
        const panel = element(root, "section", "")
        panel.setAttribute("role", "dialog")
        panel.setAttribute("aria-label", "LexiFlow")
        const header = element(panel, "header", "")
        element(header, "strong", text)
        if (window.speechSynthesis) {
            button(header, "Nghe", () => {
                const voice = new SpeechSynthesisUtterance(text)
                voice.lang = "en-US"
                speechSynthesis.speak(voice)
            })
        }
        button(header, "Đóng", close)
        if (!entries) element(panel, "p", "Không mở được từ điển.")
        else if (!entries.length) element(panel, "p", "Không tìm thấy trong từ điển.")
        entries?.forEach((entry, entryIndex) => {
            const row = element(panel, "article", "")
            element(row, "small", [entry.lemma, entry.part, entry.ipa].filter(Boolean).join(" · "))
            entry.meanings.forEach((meaning, meaningIndex) => {
                button(row, "+ " + meaning, async control => {
                    control.disabled = true
                    try {
                        const result = await browser.runtime.sendMessage({ action: "save", text, entryIndex, meaningIndex })
                        if (!Array.isArray(result?.entries)) throw Error()
                        control.textContent = "✓ Đã lưu · " + meaning
                    } catch {
                        control.disabled = false
                        control.textContent = "Thử lưu lại · " + meaning
                    }
                })
            })
        })
        if (entries?.length) element(panel, "small", "LexiFlow · thichhoc.com · CC BY-SA 4.0")
        host.addEventListener("mousedown", event => event.preventDefault())
        document.documentElement.append(host)
        const viewport = window.visualViewport
        const top = viewport?.offsetTop ?? 0
        const left = viewport?.offsetLeft ?? 0
        const bottom = top + (viewport?.height ?? innerHeight)
        const right = left + (viewport?.width ?? innerWidth)
        const gap = 74
        const below = bottom - rect.bottom - gap - 8
        const above = rect.top - top - gap - 8
        host.style.setProperty("width", Math.min(330, right - left - 12) + "px", "important")
        panel.style.maxHeight = Math.max(90, Math.min(innerHeight * 0.38, Math.max(above, below) - 22)) + "px"
        const box = host.getBoundingClientRect()
        const y = below >= box.height || below >= above ? rect.bottom + gap : rect.top - box.height - gap
        host.style.setProperty("--lf-x", Math.max(left + 6, Math.min(rect.left, right - box.width - 6)) + "px")
        host.style.setProperty("--lf-y", Math.max(top + 6, Math.min(y, bottom - box.height - 6)) + "px")
    }

    function lookupSelection() {
        close()
        const selection = window.getSelection()
        if (!selection?.rangeCount || selection.isCollapsed || document.designMode === "on") return
        const range = selection.getRangeAt(0)
        const parent = range.commonAncestorContainer
        const owner = parent.nodeType === 1 ? parent : parent.parentElement
        if (!owner || owner.isContentEditable || owner.closest("input,textarea,[role=textbox]")) return
        if (document.activeElement?.matches("input,textarea,[contenteditable=true]")) return
        const text = selection.toString().trim().replace(/\s+/g, " ")
        if (text.length > 150 || !/[a-z]/i.test(text)) return
        const id = revision
        timer = setTimeout(async () => {
            const rect = range.getBoundingClientRect()
            if (!rect.width || !rect.height || rect.bottom < 0 || rect.top > innerHeight) return
            let entries
            try {
                const result = await browser.runtime.sendMessage({ action: "lookup", text })
                entries = result?.entries
            } catch {}
            if (revision === id) show(text, rect, entries)
        }, 320)
    }

    browser.runtime.onMessage.addListener(message => {
        if (message?.action === "checkPage") return Promise.resolve({ ready: true })
    })
    document.addEventListener("selectionchange", lookupSelection, true)
    document.addEventListener("touchend", event => {
        if (!event.isTrusted || popup || event.target?.closest?.("input,textarea,[contenteditable],[role=textbox]")) return
        lookupSelection()
    }, { capture: true, passive: true })
    document.addEventListener("pointerdown", event => {
        if (popup && !event.composedPath().includes(popup)) close()
    }, true)
    document.addEventListener("keydown", event => { if (event.key === "Escape") close() })
    window.addEventListener("scroll", () => {
        if (popup) close()
    }, { passive: true })
    window.addEventListener("pagehide", close)
})()
