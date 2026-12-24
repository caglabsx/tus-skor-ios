import SwiftUI

// BİTİRDİKLERİM > DERSLER (1.4): dersler ve turlar. Bir dersi bitirince "N. TUR BİTTİ" denir, tarih
// saklanır. Bütün derslerde bir tur bitince büyük kutlama. Puan yok (tek dokunuşla işaretlenir).

enum CourseTemplates {
    static let list: [(name: String, courses: [String])] = [
        ("TUS", ["ANATOMİ", "FİZYOLOJİ", "BİYOKİMYA", "MİKROBİYOLOJİ", "PATOLOJİ", "FARMAKOLOJİ",
                 "DAHİLİYE", "PEDİATRİ", "GENEL CERRAHİ", "KADIN DOĞUM", "KÜÇÜK STAJLAR"]),
        ("YKS", ["TÜRKÇE", "EDEBİYAT", "MATEMATİK", "GEOMETRİ", "FİZİK", "KİMYA", "BİYOLOJİ", "TARİH",
                 "COĞRAFYA", "FELSEFE"]),
        ("KPSS", ["TÜRKÇE", "MATEMATİK", "TARİH", "COĞRAFYA", "VATANDAŞLIK", "GÜNCEL BİLGİLER",
                  "EĞİTİM BİLİMLERİ"]),
        ("ALES", ["SÖZEL", "SAYISAL"]),
    ]
}

enum CourseBook {
    static let maxCourses = 30

    static func courses(_ data: StudyData) -> [Course] {
        data.courses ?? []
    }

    /// Bütün derslerde bitirilen tur sayısı (en az bitirilen derse göre)
    static func fullRounds(_ data: StudyData) -> Int {
        let list = courses(data)
        guard !list.isEmpty else { return 0 }
        return list.map { $0.r.count }.min() ?? 0
    }

    @MainActor
    static func useTemplate(_ names: [String]) {
        StopwatchEngine.shared.update { d in
            var list = d.courses ?? []
            for n in names where !list.contains(where: { $0.n == n }) && list.count < maxCourses {
                list.append(Course(id: uid(), n: n, r: []))
            }
            d.courses = list
        }
    }

    @MainActor
    static func add(_ name: String) {
        let n = String(name.trimmingCharacters(in: .whitespaces).prefix(24))
        guard !n.isEmpty else { return }
        StopwatchEngine.shared.update { d in
            var list = d.courses ?? []
            guard list.count < maxCourses else { return }
            list.append(Course(id: uid(), n: n, r: []))
            d.courses = list
        }
    }

    @MainActor
    static func change(_ id: String, _ f: @escaping (inout Course) -> Void) {
        StopwatchEngine.shared.update { d in
            var list = d.courses ?? []
            if let i = list.firstIndex(where: { $0.id == id }) {
                f(&list[i])
            }
            d.courses = list
        }
    }

    @MainActor
    static func remove(_ id: String) {
        StopwatchEngine.shared.update { d in
            d.courses = (d.courses ?? []).filter { $0.id != id }
        }
    }

    static func uid() -> String {
        String(Int64(Date().timeIntervalSince1970 * 1000), radix: 36) + String(Int.random(in: 1000...9999))
    }

    /// 1. TUR, 2. TUR
    static func round(_ n: Int) -> String {
        "\(n). TUR"
    }
}

// MARK: ARCADE

/// BİTİRDİKLERİM'in üstündeki DERSLER kutusu
struct CoursesBox: View {
    @EnvironmentObject var engine: StopwatchEngine
    let onDialog: (AppDialog) -> Void

    var body: some View {
        let list = CourseBook.courses(engine.data)
        let full = CourseBook.fullRounds(engine.data)
        VStack(spacing: 0) {
            HStack {
                Text("DERSLER")
                    .foregroundColor(Pal.red)
                Spacer()
                if !list.isEmpty {
                    let next = full + 1
                    let doneNext = list.filter { $0.r.count >= next }.count
                    Text(verbatim: "\(CourseBook.round(next)): \(doneNext)/\(list.count)")
                        .foregroundColor(Pal.yellow)
                }
            }
            .font(.pixel(8))
            .padding(.top, 4)
            .padding(.bottom, 6)
            if list.isEmpty {
                Text("Derslerini ekle; her birinde kaçıncı turda olduğunu takip et. Hazır listelerden biriyle başlayabilirsin:")
                    .font(.custom("VT323-Regular", fixedSize: 20))
                    .foregroundColor(Color(rgb: 0xb8b8d0))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, 10)
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    ForEach(CourseTemplates.list, id: \.name) { t in
                        Button(t.name + " DERSLERİ") {
                            Feedback.shared.tap()
                            CourseBook.useTemplate(t.courses)
                        }
                        .buttonStyle(PillButtonStyle(kind: .secondary))
                    }
                }
                .padding(.bottom, 10)
            } else {
                ForEach(list) { c in
                    Button {
                        onDialog(.course(c.id))
                    } label: {
                        VStack(spacing: 0) {
                            HStack(spacing: 8) {
                                Text(verbatim: c.n)
                                    .foregroundColor(.white)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.6)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                RoundDots(count: c.r.count)
                                Text(verbatim: c.r.isEmpty ? "-" : CourseBook.round(c.r.count))
                                    .foregroundColor(c.r.count > full ? Pal.yellow : Pal.grey)
                                    .frame(width: 58, alignment: .trailing)
                            }
                            .font(.pixel(8))
                            .frame(height: 40)
                            Rectangle().fill(Pal.rowLine).frame(height: 2)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(c.n), \(c.r.count) tur bitti. Açmak için dokun")
                }
            }
            Button {
                onDialog(.addCourse)
            } label: {
                HStack(spacing: 8) {
                    PixelArt(sprite: .plusS, unit: 2, tint: Pal.grey)
                    Text("DERS EKLE")
                        .font(.pixel(8))
                        .foregroundColor(Pal.grey)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 40)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(list.count >= CourseBook.maxCourses)
        }
        .frame(maxWidth: .infinity)
        .pixelBox(EdgeInsets(top: 8, leading: 12, bottom: 4, trailing: 12))
    }
}

/// Bitirilen turlar: en fazla 5 kare
struct RoundDots: View {
    let count: Int

    var body: some View {
        HStack(spacing: 3) {
            ForEach(0..<5, id: \.self) { i in
                Rectangle()
                    .fill(i < count ? Pal.green : Pal.boxLine)
                    .frame(width: 7, height: 7)
            }
        }
        .accessibilityHidden(true)
    }
}

/// Bir ders: sıradaki turu bitir, son turu geri al, dersi sil
struct CourseDialog: View {
    @EnvironmentObject var engine: StopwatchEngine
    let courseID: String
    let onClose: () -> Void
    let onDialog: (AppDialog) -> Void
    @State var confirmDelete = false

    var body: some View {
        let today = DayKey.key(Date())
        if let c = CourseBook.courses(engine.data).first(where: { $0.id == courseID }) {
            VStack(spacing: 16) {
                ShadowText(text: c.n, size: 14, color: Pal.yellow, shadow: Pal.red, offset: 2)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                VStack(alignment: .leading, spacing: 8) {
                    if c.r.isEmpty {
                        Text("HENÜZ TUR BİTMEDİ")
                            .foregroundColor(Pal.grey)
                    }
                    ForEach(Array(c.r.enumerated()), id: \.offset) { i, at in
                        HStack {
                            Text(verbatim: CourseBook.round(i + 1))
                                .foregroundColor(Pal.green)
                            Spacer()
                            Text(verbatim: DayFormat.short(DayKey.key(ms: at), today: today))
                                .foregroundColor(Pal.grey)
                        }
                    }
                }
                .font(.pixel(8))
                .frame(maxWidth: .infinity, alignment: .leading)
                if confirmDelete {
                    Text("Bu ders ve turları silinsin mi?")
                        .font(.custom("VT323-Regular", fixedSize: 20))
                        .foregroundColor(.white)
                    HStack(spacing: 12) {
                        Button("VAZGEÇ") { confirmDelete = false }
                            .buttonStyle(PillButtonStyle(kind: .secondary))
                        Button("SİL") {
                            CourseBook.remove(c.id)
                            onClose()
                        }
                        .buttonStyle(PillButtonStyle(kind: .danger))
                    }
                } else {
                    Button("\(c.r.count + 1). TURU BİTİRDİM") {
                        finish(c)
                    }
                    .buttonStyle(PillButtonStyle(kind: .primary))
                    HStack(spacing: 12) {
                        if !c.r.isEmpty {
                            Button("GERİ AL") {
                                CourseBook.change(c.id) { $0.r.removeLast() }
                            }
                            .buttonStyle(PillButtonStyle(kind: .secondary))
                        }
                        Button("SİL") { confirmDelete = true }
                            .buttonStyle(PillButtonStyle(kind: .danger))
                    }
                    Button("KAPAT", action: onClose)
                        .buttonStyle(PillButtonStyle(kind: .secondary))
                }
            }
        } else {
            Color.clear.frame(height: 1)
                .onAppear(perform: onClose)
        }
    }

    private func finish(_ c: Course) {
        let before = CourseBook.fullRounds(engine.data)
        CourseBook.change(c.id) { $0.r.append(Date().ms) }
        let after = CourseBook.fullRounds(engine.data)
        if after > before, CourseBook.courses(engine.data).count >= 2 {
            Feedback.shared.fire(.badge)
            onDialog(.notice("\(after). TUR TAMAMLANDI!",
                             "Bütün derslerde \(after). turu bitirdin. Bu büyük bir iş; kendini ödüllendir!"))
        } else {
            Feedback.shared.fire(.start)
            onClose()
        }
    }
}

/// DERS EKLE
struct AddCourseDialog: View {
    let onClose: () -> Void
    @State var text = ""
    @FocusState var focused: Bool

    var body: some View {
        let empty = text.trimmingCharacters(in: .whitespaces).isEmpty
        VStack(spacing: 16) {
            ShadowText(text: "DERS EKLE", size: 16, color: Pal.yellow, shadow: Pal.red, offset: 2)
            VStack(alignment: .leading, spacing: 8) {
                Text("DERSİN ADI")
                    .font(.pixel(8))
                    .foregroundColor(Pal.red)
                TextField("", text: $text)
                    .textFieldStyle(.plain)
                    .font(.pixel(10))
                    .foregroundColor(.white)
                    .tint(Pal.yellow)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .focused($focused)
                    .onSubmit {
                        if !empty {
                            save()
                        }
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 44)
                    .background(Color.black)
                    .overlay(Rectangle().strokeBorder(focused ? Pal.yellow : Pal.boxLine, lineWidth: 2))
                    .accessibilityLabel("Dersin adı")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 12) {
                Button("VAZGEÇ", action: onClose)
                    .buttonStyle(PillButtonStyle(kind: .secondary))
                Button("EKLE", action: save)
                    .buttonStyle(PillButtonStyle(kind: .primary))
                    .disabled(empty)
            }
        }
        .onChange(of: text) { _, newValue in
            let up = String(newValue.uppercased(with: Locale(identifier: "tr_TR")).prefix(24))
            if up != newValue {
                text = up
            }
        }
        .task { @MainActor in
            try? await Task.sleep(nanoseconds: 350_000_000)
            focused = true
        }
    }

    private func save() {
        CourseBook.add(text)
        onClose()
    }
}
