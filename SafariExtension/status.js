const check = document.querySelector("#check")
const page = document.querySelector("#page")
const dictionary = document.querySelector("#dictionary")

async function checkPage() {
    try {
        const [tab] = await browser.tabs.query({ active: true, currentWindow: true })
        const result = await browser.tabs.sendMessage(tab.id, { action: "checkPage" })
        if (result?.ready) return "Đã kết nối với trang. Đóng bảng này rồi nhấn giữ một từ tiếng Anh trong bài viết."
    } catch {}
    return "Chưa kết nối được với trang. Kiểm tra quyền của LexiFlow trên trang này rồi tải lại trang. Hãy thử một trang web thông thường nếu bạn đang đọc PDF."
}

async function checkDictionary() {
    try {
        const result = await browser.runtime.sendNativeMessage("com.nguyencongthu.lexiflow.ios", {
            action: "lookup", text: "jellyfish"
        })
        if (result?.entries?.length) return "Từ điển hoạt động · jellyfish → sứa"
    } catch {}
    return "Không mở được từ điển. Hãy mở lại LexiFlow rồi thử lại."
}

async function run() {
    check.disabled = true
    try {
        await Promise.all([[page, checkPage], [dictionary, checkDictionary]].map(async ([label, request]) => {
            label.textContent = "Đang kiểm tra…"
            label.textContent = await Promise.race([
                request(), new Promise(resolve => setTimeout(() => resolve("Quá thời gian chờ. Hãy thử lại."), 6000))
            ])
        }))
    } finally {
        check.disabled = false
    }
}

check.onclick = run
run()
