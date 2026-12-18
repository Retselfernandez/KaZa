import SwiftUI

struct AboutView: View {
    private var versionText: String {
        let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(short) (\(build))"
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                Image("KaZaAppIcon")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 96, height: 96)
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .shadow(color: Color.black.opacity(0.18), radius: 12, x: 0, y: 6)
                    .padding(.top, 12)

                KaZaBrandHeader(height: 50, alignment: .center)

                VStack(alignment: .leading, spacing: 10) {
                    Text("Tu hogar financiero global")
                        .font(.headline)
                        .foregroundStyle(Color.ink)
                    Text("KaZa reúne tus cuentas, gastos, inversiones y metas de ahorro en un solo lugar, en varias monedas y con reparto proporcional de los gastos familiares.")
                        .font(.subheadline)
                        .foregroundStyle(Color.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .appCard()

                VStack(spacing: 12) {
                    aboutRow(icon: "person.fill", title: "Desarrollada por", value: "Retsel")
                    Divider()
                    aboutRow(icon: "info.circle.fill", title: "Versión", value: versionText)
                    Divider()
                    aboutRow(icon: "lock.iphone", title: "Privacidad", value: "Local-first")
                }
                .appCard()

                Text("Gestiona las finanzas de tu hogar con claridad y sin compartir credenciales bancarias.")
                    .font(.caption)
                    .foregroundStyle(Color.muted)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 8)
            }
            .padding(16)
            .padding(.bottom, 24)
        }
        .background(Color.appBackground.ignoresSafeArea())
        .navigationTitle("Acerca de KaZa")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func aboutRow(icon: String, title: String, value: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.accentGreen)
                .frame(width: 28, height: 28)
                .background(Color.accentSoft)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            Text(title)
                .font(.subheadline)
                .foregroundStyle(Color.muted)
            Spacer()
            Text(value)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.ink)
        }
    }
}
