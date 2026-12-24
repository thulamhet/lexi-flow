browser.runtime.onMessage.addListener((message, sender) => {
    if (sender.id !== browser.runtime.id || !sender.tab) return
    return browser.runtime.sendNativeMessage("com.nguyencongthu.lexiflow.ios", message)
})
