import SwiftUI

struct ErrorMessage: View {
    let message: String

    var body: some View {
        Text(message).foregroundStyle(AppColors.error)
    }
}
