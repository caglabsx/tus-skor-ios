import SwiftUI

// SINAV TARİHİ (1.3): AYARLAR'dan seçilir; ana ekranda "SINAVA 87 GÜN" yazar. Seçilmezse hiçbir yerde görünmez.

enum ExamDate {
    /// "yyyy-MM-dd"
    static let key = "ayar.sinavTarihi"

    static var current: String? {
        UserDefaults.standard.string(forKey: key)
    }

    static func set(_ day: String?) {
        if let day {
            UserDefaults.standard.set(day, forKey: key)
        } else {
            UserDefaults.standard.removeObject(forKey: key)
        }
    }

    /// Sınava kalan gün (sınav günü 0); tarih yoksa ya da geçtiyse nil
    static func daysLeft(_ exam: String?, now: Date) -> Int? {
        guard let exam else { return nil }
        let n = DayKey.number(exam) - DayKey.number(DayKey.key(now))
        return n >= 0 ? n : nil
    }

    /// Ana ekrandaki yazı: "SINAVA 87 GÜN", "SINAVA 1 GÜN", "BUGÜN SINAV GÜNÜ!"
    static func line(_ exam: String?, now: Date) -> String? {
        guard let n = daysLeft(exam, now: now) else { return nil }
        return n == 0 ? "BUGÜN SINAV GÜNÜ!" : "SINAVA \(n) GÜN"
    }

    /// Takvim gününden (gece yarısı) anahtar; DayKey.key sabah 4'e kadar önceki güne saydığı için kullanılmaz
    static func dayKey(_ date: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return DayKey.make(c.year ?? 2027, c.month ?? 1, c.day ?? 1)
    }

    /// Tarih çarkının ilk değeri: seçili tarih, yoksa üç ay sonrası
    static var pickerStart: Date {
        let start = current.map { date($0) } ?? Date().addingTimeInterval(90 * 86_400)
        return max(start, Date())
    }

    static func date(_ day: String) -> Date {
        let p = DayKey.parts(day)
        return Calendar.current.date(from: DateComponents(year: p.y, month: p.m, day: p.d, hour: 12)) ?? Date()
    }
}

// MARK: ARCADE

/// AYARLAR: SINAV kutusu
struct ExamSettingsBox: View {
    @AppStorage(ExamDate.key) private var exam = ""
    let onDialog: (AppDialog) -> Void

    init(onDialog: @escaping (AppDialog) -> Void) {
        self.onDialog = onDialog
    }

    var body: some View {
        VStack(spacing: 0) {
            Text("SINAV")
                .font(.pixel(8))
                .foregroundColor(Pal.red)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 4)
                .padding(.bottom, 6)
            Button {
                onDialog(.examDate)
            } label: {
                HStack {
                    Text("SINAV TARİHİ")
                        .font(.pixel(9))
                        .foregroundColor(.white)
                    Spacer()
                    Text(verbatim: exam.isEmpty ? "SEÇİLMEDİ" : DayFormat.long(exam))
                        .font(.pixel(8))
                        .foregroundColor(exam.isEmpty ? Pal.grey : Pal.yellow)
                    PixelArt(sprite: .chevron, unit: 2, tint: Pal.grey)
                }
                .frame(height: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(exam.isEmpty ? "Sınav tarihi seçilmedi" : "Sınav tarihi \(DayFormat.long(exam))")
            Text("Seçersen ana ekranda sınava kalan gün yazar.")
                .font(.custom("VT323-Regular", fixedSize: 20))
                .foregroundColor(Color(rgb: 0xb8b8d0))
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 6)
        }
        .frame(maxWidth: .infinity)
        .pixelBox(EdgeInsets(top: 8, leading: 12, bottom: 4, trailing: 12))
    }
}

/// SINAV TARİHİ penceresi: tarih çarkı, KAYDET, (seçiliyse) KALDIR ve VAZGEÇ
struct ExamDateDialog: View {
    let onClose: () -> Void
    @State private var date: Date

    init(onClose: @escaping () -> Void) {
        self.onClose = onClose
        _date = State(initialValue: ExamDate.pickerStart)
    }

    var body: some View {
        VStack(spacing: 14) {
            ShadowText(text: "SINAV TARİHİ", size: 14, color: Pal.yellow, shadow: Pal.red, offset: 2)
            DatePicker("", selection: $date, in: Calendar.current.startOfDay(for: Date())..., displayedComponents: .date)
                .datePickerStyle(.wheel)
                .labelsHidden()
                .environment(\.locale, Locale(identifier: "tr_TR"))
                .colorScheme(.dark)
                .frame(maxHeight: 180)
                .clipped()
            Button("KAYDET") {
                ExamDate.set(ExamDate.dayKey(date))
                Feedback.shared.tap()
                onClose()
            }
            .buttonStyle(PillButtonStyle(kind: .primary))
            if ExamDate.current != nil {
                Button("TARİHİ KALDIR") {
                    ExamDate.set(nil)
                    onClose()
                }
                .buttonStyle(PillButtonStyle(kind: .secondary))
            }
            Button("VAZGEÇ", action: onClose)
                .buttonStyle(PillButtonStyle(kind: .secondary))
        }
    }
}

// MARK: CHRONIE OS

/// AYARLAR: Sınav kutusu
struct OSExamSettingsBox: View {
    @AppStorage(ExamDate.key) private var exam = ""
    let onDialog: (AppDialog) -> Void

    init(onDialog: @escaping (AppDialog) -> Void) {
        self.onDialog = onDialog
    }

    var body: some View {
        OSGroupBox(title: "Sınav") {
            VStack(alignment: .leading, spacing: 8) {
                Text(verbatim: exam.isEmpty ? "Sınav tarihi seçilmedi." : "Sınav tarihi: " + OSFmt.cap(DayFormat.long(exam)))
                    .font(OSPal.text(24))
                    .foregroundColor(OSPal.ink)
                OSWideButton(icon: .osCal, title: exam.isEmpty ? "Sınav tarihi seç…" : "Değiştir…", height: 40) {
                    onDialog(.examDate)
                }
                OSHelpText(text: "Seçersen ana pencerede sınava kalan gün yazar.")
            }
        }
    }
}

struct OSExamDateDialog: View {
    let onClose: () -> Void
    @State private var date: Date

    init(onClose: @escaping () -> Void) {
        self.onClose = onClose
        _date = State(initialValue: ExamDate.pickerStart)
    }

    var body: some View {
        OSDialogWindow(title: "Sınav tarihi", icon: .osCal, onClose: onClose) {
            VStack(alignment: .leading, spacing: 12) {
                DatePicker("", selection: $date, in: Calendar.current.startOfDay(for: Date())..., displayedComponents: .date)
                    .datePickerStyle(.wheel)
                    .labelsHidden()
                    .environment(\.locale, Locale(identifier: "tr_TR"))
                    .colorScheme(.light)
                    .frame(maxWidth: .infinity)
                    .frame(maxHeight: 180)
                    .clipped()
                    .padding(4)
                    .osField()
                OSDialogButtons(items: buttons)
            }
        }
    }

    private var buttons: [OSDialogButtons.Item] {
        var list: [OSDialogButtons.Item] = [
            .init(title: "Kaydet", isDefault: true) {
                ExamDate.set(ExamDate.dayKey(date))
                Feedback.shared.tap()
                onClose()
            },
        ]
        if ExamDate.current != nil {
            list.append(.init(title: "Kaldır") {
                ExamDate.set(nil)
                onClose()
            })
        }
        list.append(.init(title: "Vazgeç", action: onClose))
        return list
    }
}

// MARK: UZAY

/// AYARLAR: SINAV bölümü
struct UzayExamSettings: View {
    @AppStorage(ExamDate.key) private var exam = ""
    let onDialog: (AppDialog) -> Void

    init(onDialog: @escaping (AppDialog) -> Void) {
        self.onDialog = onDialog
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            UzaySection(title: "SINAV")
                .padding(.top, 12)
            Text(verbatim: exam.isEmpty ? "SINAV TARİHİ SEÇİLMEDİ" : "SINAV TARİHİ: " + DayFormat.long(exam))
                .font(UzayPal.vt(13.33))
                .foregroundColor(exam.isEmpty ? UzayPal.dim : UzayPal.bright)
                .padding(.horizontal, UzayM.text)
                .padding(.top, 6)
            Button(exam.isEmpty ? "SINAV TARİHİ SEÇ" : "DEĞİŞTİR") {
                Feedback.shared.tap()
                onDialog(.examDate)
            }
            .buttonStyle(UzayButtonStyle(height: 29.33))
            .padding(.horizontal, UzayM.box)
            .padding(.top, 6)
            UzayHelp(text: "Seçersen ana ekranın monitöründe sınava kalan gün yazar.")
                .padding(.horizontal, UzayM.text)
                .padding(.top, 4)
        }
    }
}

struct UzayExamDateDialog: View {
    let onClose: () -> Void
    @State private var date: Date

    init(onClose: @escaping () -> Void) {
        self.onClose = onClose
        _date = State(initialValue: ExamDate.pickerStart)
    }

    var body: some View {
        VStack(spacing: 10) {
            UzayDialogTitle(text: "SINAV TARİHİ")
            DatePicker("", selection: $date, in: Calendar.current.startOfDay(for: Date())..., displayedComponents: .date)
                .datePickerStyle(.wheel)
                .labelsHidden()
                .environment(\.locale, Locale(identifier: "tr_TR"))
                .colorScheme(.dark)
                .tint(UzayPal.bright)
                .frame(maxHeight: 170)
                .clipped()
            UzayDialogOK(label: "KAYDET") {
                ExamDate.set(ExamDate.dayKey(date))
                Feedback.shared.tap()
                onClose()
            }
            if ExamDate.current != nil {
                Button("TARİHİ KALDIR") {
                    ExamDate.set(nil)
                    onClose()
                }
                .buttonStyle(UzayButtonStyle(height: 32))
            }
            Button("VAZGEÇ", action: onClose)
                .buttonStyle(UzayButtonStyle(height: 32))
        }
    }
}
