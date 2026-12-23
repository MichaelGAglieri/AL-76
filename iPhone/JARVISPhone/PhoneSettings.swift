import AVFoundation
import SwiftUI

/// The settings of the phone: who answers, the voice, the Mac, the user and the university.
struct PhoneSettings: View {
    @ObservedObject var assistant: Assistant
    @Environment(\.dismiss) private var dismiss
    @State private var choice = PhoneBrain.choice
    @State private var config = JarvisConfig.load()
    @State private var voice = PhoneVoice.chosen
    @AppStorage("robotAntenna") private var antenna = true
    @AppStorage("robotCape") private var cape = true

    var body: some View {
        NavigationStack {
            Form {
                brainSection
                Section {
                    Toggle("Rispondi a voce", isOn: $assistant.speaks)
                    Picker("Voce", selection: $voice) {
                        Text("La migliore").tag("")
                        ForEach(PhoneVoice.voices("it"), id: \.identifier) { Text(name(of: $0)).tag($0.identifier) }
                    }
                    .onChange(of: voice) { _, new in PhoneVoice.chosen = new }
                    Toggle("Ascolta «Ehi Al»", isOn: $assistant.earEnabled)
                } header: {
                    Text("Voce")
                } footer: {
                    Text("L'ascolto funziona solo con l'app aperta e avviene su questo dispositivo. Voci migliori si scaricano in Impostazioni › Accessibilità › Contenuto letto › Voci.")
                }
                Section("Mac") {
                    NavigationLink {
                        PairingView(assistant: assistant)
                    } label: {
                        LabeledContent("Collegamento", value: assistant.isConnected ? "Collegato" : assistant.isPaired ? "Non raggiunto" : "Facoltativo")
                    }
                }
                Section("Tu") {
                    TextField("Nome", text: $config.userName)
                    TextField("Cosa è utile che sappia di te", text: $config.userAbout, axis: .vertical)
                }
                Section {
                    NavigationLink("Università") { UniversitySettings(config: $config) }
                }
                if RobotView.modelURL != nil {
                    Section("Robottino") {
                        Toggle("Antenna", isOn: look($antenna))
                        Toggle("Mantello", isOn: look($cape))
                    }
                    Section { Text(RobotView.credit).font(.footnote).foregroundStyle(.secondary) }
                }
            }
            .navigationTitle("Impostazioni")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Fine") { dismiss() } }
            }
            .onDisappear { config.save() }
        }
    }

    private var brainSection: some View {
        Section {
            Picker("Chi risponde", selection: $choice) {
                ForEach(BrainKind.allCases) { Text($0.title).tag($0) }
            }
            .onChange(of: choice) { _, new in PhoneBrain.choice = new }
            LabeledContent("Apple Intelligence", value: PhoneBrain.appleProblem == nil ? "Pronta" : "Non pronta")
            if let problem = PhoneBrain.appleProblem { Text(problem).font(.footnote).foregroundStyle(.secondary) }
            ForEach(BrainKind.cloud) { kind in
                NavigationLink {
                    BrainKeyPage(kind: kind)
                } label: {
                    LabeledContent(kind.title, value: kind.key == nil ? "Senza chiave" : "Chiave salvata")
                }
            }
        } header: {
            Text("Cervello")
        } footer: {
            Text("Timer, agenda, studio, meteo e gli altri comandi fissi non usano nessuna IA. «Automatico» usa il servizio di cui hai messo la chiave, poi Apple Intelligence, poi il Mac. Con un servizio esterno la richiesta, le ultime frasi e i ricordi di AL-76 vanno a quel servizio; con Apple Intelligence restano qui.")
        }
    }

    /// The robottino changes at once, behind the settings.
    private func look(_ value: Binding<Bool>) -> Binding<Bool> {
        Binding(get: { value.wrappedValue }, set: {
            value.wrappedValue = $0
            NotificationCenter.default.post(name: RobotLook.changed, object: nil)
        })
    }

    private func name(of voice: AVSpeechSynthesisVoice) -> String {
        switch voice.quality {
        case .premium: return voice.name + " (premium)"
        case .enhanced: return voice.name + " (migliorata)"
        default: return voice.name
        }
    }
}

/// The key of one service: typed here by the user, kept in the Keychain of this device.
private struct BrainKeyPage: View {
    let kind: BrainKind
    @State private var key = ""
    @State private var saved = false
    @State private var models: [String] = []
    @State private var model = ""
    @State private var message = ""
    @State private var loading = false

    private var site: String {
        switch kind {
        case .claude: return "platform.claude.com"
        case .openai: return "platform.openai.com"
        default: return "aistudio.google.com"
        }
    }

    var body: some View {
        Form {
            Section {
                SecureField(saved ? "Chiave salvata: scrivi per cambiarla" : "Chiave API", text: $key)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                Button("Salva e prova") { save() }.disabled(key.trimmingCharacters(in: .whitespaces).isEmpty || loading)
                if saved { Button("Togli la chiave", role: .destructive) { remove() } }
            } footer: {
                Text("Si crea su \(site). È un conto a consumo, separato dall'abbonamento: controlla lì prezzi e limite di spesa. La chiave resta nel portachiavi di questo dispositivo.")
            }
            if saved {
                Section("Modello") {
                    if models.isEmpty {
                        LabeledContent("In uso", value: model.isEmpty ? "Il primo disponibile" : model)
                    } else {
                        Picker("Modello", selection: $model) {
                            if !models.contains(model) { Text(model.isEmpty ? "Scegli" : model).tag(model) }
                            ForEach(models, id: \.self) { Text($0).tag($0) }
                        }
                        .onChange(of: model) { _, new in kind.model = new }
                    }
                }
            }
            if loading { ProgressView() }
            if !message.isEmpty { Text(message).foregroundStyle(.secondary) }
        }
        .navigationTitle(kind.title)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            saved = kind.key != nil
            model = kind.model
            if saved { load() }
        }
    }

    private func save() {
        guard kind.save(key: key) else { message = "Non riesco a salvare la chiave."; return }
        key = ""
        saved = true
        load()
    }

    private func remove() {
        _ = kind.save(key: "")
        saved = false
        models = []
        message = ""
    }

    private func load() {
        loading = true
        message = ""
        Task {
            do {
                models = try await PhoneBrain.models(kind)
                if model.isEmpty, let first = models.first { model = first; kind.model = first }
                message = models.isEmpty ? "La chiave funziona, ma non vedo modelli adatti." : "La chiave funziona."
            } catch {
                message = error.localizedDescription
            }
            loading = false
        }
    }
}

/// The same data as Impostazioni › Università on the Mac.
private struct UniversitySettings: View {
    @Binding var config: JarvisConfig
    @State private var user = ""
    @State private var password = ""
    @State private var message = ""

    var body: some View {
        Form {
            Section {
                TextField("Nome", text: $config.universityName)
                TextField("Indirizzo del server", text: $config.universityServer).keyboardType(.URL)
                TextField("User-Agent (facoltativo)", text: $config.universityAgent)
            } footer: {
                Text("Gli stessi valori che hai sul Mac in Impostazioni › Università. AL-76 legge soltanto: non può iscriverti, firmare o accettare voti.")
            }
            Section("Accesso") {
                TextField("Nome utente", text: $user).textContentType(.username)
                SecureField("Password", text: $password).textContentType(.password)
                Button("Salva e prova") { save() }.disabled(user.isEmpty || password.isEmpty || config.universityServer.isEmpty)
                if !message.isEmpty { Text(message).foregroundStyle(.secondary) }
            }
        }
        .textInputAutocapitalization(.never)
        .autocorrectionDisabled()
        .navigationTitle("Università")
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear { config.save() }
    }

    private func save() {
        config.save()
        UniversityClient.saveCredentials(username: user, password: password)
        password = ""
        message = "Provo…"
        Task {
            do {
                _ = try await UniversityClient.shared.get("user/me")
                message = "Accesso riuscito."
            } catch {
                message = error.localizedDescription
            }
        }
    }
}
