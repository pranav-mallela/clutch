import SwiftUI

/// First run: find Clutch on the Wi-Fi, then enter the 6-digit code from Clutch's settings
struct PairView: View {
    @EnvironmentObject var client: ClutchClient
    @StateObject private var discovery = Discovery()
    @State private var chosen: Discovery.Mac?
    @State private var typing = false
    @State private var address = ""

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 40)
            Ball().frame(width: 76, height: 76)
            Text("Clutch remote").font(.system(size: 26, weight: .bold)).padding(.top, 16)

            if let mac = chosen {
                CodeEntry(mac: mac) { chosen = nil }
            } else {
                Text("Open Clutch on your Mac. Your iPhone needs to be on the same Wi-Fi.")
                    .font(.system(size: 15)).foregroundStyle(Theme.dim).multilineTextAlignment(.center)
                    .padding(.top, 8).padding(.horizontal, 30)
                if let n = client.notice {
                    Text(n).font(.system(size: 14)).foregroundStyle(Theme.live).multilineTextAlignment(.center)
                        .padding(.top, 12).padding(.horizontal, 30)
                }
                macList.padding(.top, 26)
            }
            Spacer()
        }
        .padding(.horizontal, 20)
        .onAppear { discovery.start() }
        .onDisappear { discovery.stop() }
        .sheet(isPresented: $typing) { addressSheet }
    }

    private var macList: some View {
        VStack(spacing: 8) {
            ForEach(discovery.macs) { mac in
                Button { Haptics.tap(); chosen = mac } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "laptopcomputer").font(.system(size: 20)).foregroundStyle(Theme.accent)
                        Text(mac.name).font(.system(size: 17, weight: .semibold)).foregroundStyle(Theme.text)
                        Spacer()
                        Image(systemName: "chevron.right").foregroundStyle(Theme.faint)
                    }
                    .padding(.horizontal, 16).frame(height: 56)
                    .background(Theme.card, in: RoundedRectangle(cornerRadius: 14))
                }
            }
            if discovery.macs.isEmpty {
                HStack(spacing: 10) {
                    ProgressView().tint(Theme.faint)
                    Text("Looking for Clutch…").foregroundStyle(Theme.faint)
                }
                .frame(height: 56)
            }
            Button("Enter an address instead") { typing = true }
                .font(.system(size: 14)).foregroundStyle(Theme.accent).padding(.top, 10)
        }
    }

    private var addressSheet: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("my-mac.local or 192.168.1.20", text: $address)
                        .textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.URL)
                } footer: {
                    Text("Shown in Clutch under Settings, Phone remote.")
                }
            }
            .navigationTitle("Mac address").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { typing = false } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Next") {
                        if let url = ClutchClient.address(from: address) {
                            chosen = Discovery.Mac(name: url.host() ?? "Mac", url: url)
                            typing = false
                        }
                    }
                    .disabled(ClutchClient.address(from: address) == nil)
                }
            }
        }
        .presentationDetents([.medium])
    }
}

/// Six boxes over one hidden number field; pairs as soon as all six digits are in
private struct CodeEntry: View {
    @EnvironmentObject var client: ClutchClient
    let mac: Discovery.Mac
    let back: () -> Void
    @State private var code = ""
    @State private var error: String?
    @State private var busy = false
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 0) {
            Text("Enter the code shown in Clutch, under Settings, Phone remote.")
                .font(.system(size: 15)).foregroundStyle(Theme.dim).multilineTextAlignment(.center)
                .padding(.top, 8).padding(.horizontal, 30)
            Text(mac.name).font(.system(size: 13)).foregroundStyle(Theme.faint).padding(.top, 6)

            ZStack {
                TextField("", text: $code)
                    .keyboardType(.numberPad).textContentType(.oneTimeCode)
                    .focused($focused).opacity(0.02)
                    .onChange(of: code) { _, v in
                        let digits = String(v.filter(\.isNumber).prefix(6))
                        if digits != v { code = digits }
                        error = nil
                        if digits.count == 6 { Task { await pair() } }
                    }
                HStack(spacing: 8) {
                    ForEach(0..<6, id: \.self) { i in
                        let ch = i < code.count ? String(Array(code)[i]) : ""
                        Text(ch).font(.system(size: 26, weight: .semibold)).monospacedDigit()
                            .frame(width: 44, height: 56)
                            .background(Theme.tile, in: RoundedRectangle(cornerRadius: 11))
                            .overlay(RoundedRectangle(cornerRadius: 11)
                                .stroke(Theme.accent, lineWidth: focused && i == min(code.count, 5) ? 2 : 0))
                    }
                }
                .allowsHitTesting(false)
            }
            .contentShape(Rectangle())
            .onTapGesture { focused = true }
            .padding(.top, 26)

            Text(error ?? " ").font(.system(size: 14)).foregroundStyle(Theme.live)
                .multilineTextAlignment(.center).padding(.top, 10).padding(.horizontal, 20)

            Button { Task { await pair() } } label: {
                Group { if busy { ProgressView().tint(.black) } else { Text("Pair") } }
                    .font(.system(size: 17, weight: .semibold)).foregroundStyle(.black)
                    .frame(maxWidth: .infinity).frame(height: 50)
                    .background(Theme.accent.opacity(code.count == 6 ? 1 : 0.45), in: RoundedRectangle(cornerRadius: 13))
            }
            .disabled(code.count != 6 || busy).padding(.top, 8)

            Button("Choose another Mac", action: back)
                .font(.system(size: 14)).foregroundStyle(Theme.faint).padding(.top, 16)
        }
        .onAppear { focused = true }
    }

    private func pair() async {
        guard code.count == 6, !busy else { return }
        busy = true
        defer { busy = false }
        do {
            try await client.pair(with: mac.url, name: mac.name, code: code)
            Haptics.tap()
        } catch {
            self.error = error.localizedDescription
            code = ""
            Haptics.heavy()
        }
    }
}

/// The app's basketball mark, drawn so the pairing screen doesn't need a separate image
struct Ball: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 18).fill(Theme.tile)
            Circle().fill(RadialGradient(colors: [Color(red: 1, green: 0.62, blue: 0.25), Color(red: 0.86, green: 0.36, blue: 0.08)],
                                          center: UnitPoint(x: 0.35, y: 0.3), startRadius: 0, endRadius: 34))
                .padding(14)
            Circle().stroke(Color(red: 0.12, green: 0.06, blue: 0.03), lineWidth: 2).padding(14)
            Rectangle().fill(Color(red: 0.12, green: 0.06, blue: 0.03)).frame(width: 2).padding(.vertical, 14)
            Rectangle().fill(Color(red: 0.12, green: 0.06, blue: 0.03)).frame(height: 2).padding(.horizontal, 14)
        }
    }
}
