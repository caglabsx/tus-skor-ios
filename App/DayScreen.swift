import SwiftUI

/// Açık olan gün sayfası; `from`: geri düğmesinin döneceği yer.
struct DayRoute: Equatable {
    let key: String
    let from: AppTab
}

/// GÜN sayfası: günün skoru, oturumlar, notlar, izin günü ve süre ekleme.
struct DayScreen: View {
    @EnvironmentObject var engine: StopwatchEngine
    let route: DayRoute
    let onBack: () -> Void
    let onDialog: (AppDialog) -> Void

    var body: some View {
        TimelineView(.periodic(from: .now, by: engine.phase == .running ? 1 : 30)) { context in
            ScrollView {
                page(now: context.date)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
        }
    }

    private func page(now: Date) -> some View {
        let key = route.key
        let today = DayKey.key(now)
        let totals = engine.dayTotals(at: now)
        let total = totals[key] ?? 0
        let sessions = engine.sessions(on: key)
        let live = engine.livePart(on: key, at: now)
        let count = sessions.count + (live == nil ? 0 : 1)
        let izin = engine.isIzin(key)
        let rank = DayStats.monthRank(key, totals: totals)
        let running = engine.phase == .running

        return VStack(spacing: 14) {
            HStack {
                BackLink(label: route.from == .saat ? "SAAT" : "TAKVİM", action: onBack)
                Spacer(minLength: 8)
                if ReleaseCut.allows(key) {
                    IzinToggle(on: izin) {
                        engine.setIzin(key, !izin)
                    }
                }
            }
            ShadowText(text: DayFormat.long(key), size: 16, color: Pal.yellow, shadow: Pal.red, offset: 2)
            ScoreBox(total: total, count: count, izin: izin, rank: rank)
            VStack(spacing: 6) {
                HStack {
                    Text("OTURUMLAR").foregroundColor(Pal.red)
                    Spacer()
                    Text(verbatim: "\(count) KAYIT").foregroundColor(Pal.grey)
                }
                .font(.pixel(8))
                .padding(.trailing, 8)
                if count == 0 {
                    Text("KAYIT YOK")
                        .font(.pixel(9))
                        .foregroundColor(Pal.grey)
                        .frame(maxWidth: .infinity)
                        .frame(height: 40)
                } else {
                    ForEach(sessions) { s in
                        SessionRow(session: s,
                                   onEdit: { onDialog(.edit(s)) },
                                   onDelete: { onDialog(.delete(s)) })
                    }
                    if let part = live {
                        LiveRow(label: liveLabel(part, key: key, today: today, running: running),
                                running: running,
                                seconds: Int(part.ms / 1000))
                    }
                    HStack {
                        Text("TOPLAM").foregroundColor(Pal.grey)
                        Spacer()
                        Text(verbatim: TimeText.hmShort(total)).foregroundColor(Pal.yellow)
                    }
                    .font(.pixel(9))
                    .frame(height: 30)
                    .padding(.trailing, 44)
                    let rest = engine.breaks(key, at: now)
                    if rest.count > 0 {
                        HStack {
                            Text("MOLA").foregroundColor(Pal.grey)
                            Spacer()
                            Text(verbatim: "\(rest.count) KEZ · " + TimeText.hmShort(rest.seconds))
                                .foregroundColor(Pal.cyan)
                        }
                        .font(.pixel(9))
                        .frame(height: 30)
                        .padding(.trailing, 44)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("Mola: \(rest.count) kez, toplam \(TimeText.spoken(rest.seconds))")
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .pixelBox(EdgeInsets(top: 12, leading: 12, bottom: 10, trailing: 4))
            if ReleaseCut.allows(key) {
                NoteField(dayKey: key)
                AddTimeButton {
                    onDialog(.add(key))
                }
            } else {
                // Çıkıştan (12 Aralık 2026) önceki günlere kayıt girilmez
                ArcadeNote(text: ReleaseCut.notice)
                    .padding(.horizontal, 4)
            }
            if count > 0 && total > 0 {
                SaveToPhotosButton(seconds: total, week: false, onDialog: onDialog)
            }
        }
        .padding(.top, 2)
        .padding(.bottom, 16)
    }

    /// Süren oturum: bugünse "15:02-ŞİMDİ" (molada "15:02-MOLA"), gece yarısını geçen önceki gün için saat aralığı.
    private func liveLabel(_ part: DayPart, key: String, today: String, running: Bool) -> String {
        if key == today {
            return "\(DayFormat.clock(part.s))-\(running ? "ŞİMDİ" : "MOLA")"
        }
        return "\(DayFormat.clock(part.s))-\(DayFormat.clock(part.e))"
    }
}

struct ScoreBox: View {
    let total: Int
    let count: Int
    let izin: Bool
    let rank: Int

    var body: some View {
        if count == 0 && izin {
            VStack(spacing: 14) {
                Text("İZİN GÜNÜ")
                    .font(.pixel(8))
                    .foregroundColor(Pal.lav)
                PixelArt(sprite: .cat, unit: 6)
                Text("İYİ DİNLENMELER")
                    .font(.pixel(10))
                    .foregroundColor(Pal.lav)
            }
            .frame(maxWidth: .infinity)
            .pixelBox(EdgeInsets(top: 16, leading: 4, bottom: 16, trailing: 4), fill: Pal.lavBG, line: Pal.lavLine)
        } else if count == 0 {
            VStack(spacing: 12) {
                Text("GÜNÜN SKORU")
                    .font(.pixel(8))
                    .foregroundColor(Pal.red)
                ShadowText(text: "00:00", size: 38, color: Color(rgb: 0x5c4d00), shadow: Color(rgb: 0x3a1010), offset: 4)
            }
            .frame(maxWidth: .infinity)
            .pixelBox(EdgeInsets(top: 14, leading: 4, bottom: 18, trailing: 4))
        } else {
            VStack(spacing: 12) {
                Text("GÜNÜN SKORU")
                    .font(.pixel(8))
                    .foregroundColor(Pal.red)
                ShadowText(text: TimeText.hm(total), size: 38, color: Pal.yellow, shadow: Pal.red, offset: 4)
                HStack(spacing: 8) {
                    PixelArt(sprite: .icTrophy, unit: 2, tint: Pal.yellow)
                    Text(verbatim: DayStats.rankText(rank))
                        .font(.pixel(8))
                        .foregroundColor(Pal.cyan)
                        .fixedSize()
                }
                .accessibilityElement(children: .combine)
            }
            .frame(maxWidth: .infinity)
            .pixelBox(EdgeInsets(top: 14, leading: 4, bottom: 14, trailing: 4))
        }
    }
}

struct IzinToggle: View {
    let on: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                PixelArt(sprite: .cat, unit: 1.5)
                Text("İZİN GÜNÜ")
                    .font(.pixel(8))
                    .foregroundColor(Pal.lav)
                    .fixedSize()
            }
            .padding(.horizontal, 12)
            .frame(height: 40)
            .background(on ? Pal.lavBG : Pal.boxBG)
            .overlay(Rectangle().strokeBorder(on ? Pal.lav : Pal.boxLine, lineWidth: 2))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("İzin günü")
        .accessibilityValue(on ? "açık" : "kapalı")
        .accessibilityAddTraits(.isToggle)
    }
}

struct SessionIcon: View {
    let manual: Bool

    var body: some View {
        PixelArt(sprite: manual ? .plusS : .playS, unit: 2, tint: manual ? Pal.cyan : Pal.green)
            .frame(width: 12)
    }
}

/// Kayıt satırı: dokununca süre düzeltilir, ✕ ile silinir.
struct SessionRow: View {
    let session: StudySession
    let onEdit: () -> Void
    let onDelete: () -> Void

    var body: some View {
        let label = DayFormat.sessionLabel(session)
        let dur = TimeText.hmShort(session.dur)
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                Button(action: onEdit) {
                    HStack(spacing: 10) {
                        SessionIcon(manual: session.k == "man")
                        Text(verbatim: label)
                            .font(.pixel(9))
                            .foregroundColor(.white)
                            .lineLimit(1)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text(verbatim: dur)
                            .font(.pixel(9))
                            .foregroundColor(Pal.yellow)
                            .fixedSize()
                    }
                    .frame(maxHeight: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(label), \(dur), düzelt")
                Button(action: onDelete) {
                    PixelArt(sprite: .xS, unit: 2, tint: Pal.grey)
                        .frame(width: 44, height: 40)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Kaydı sil")
            }
            .frame(height: 40)
            Rectangle()
                .fill(Pal.rowLine)
                .frame(height: 2)
        }
    }
}

/// Şu an süren oturum: düzeltilemez, silinemez.
struct LiveRow: View {
    let label: String
    let running: Bool
    let seconds: Int

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                PixelArt(sprite: running ? .playS : .pauseS, unit: 2, tint: running ? Pal.green : Pal.yellow)
                    .frame(width: 12)
                Text(verbatim: label)
                    .font(.pixel(9))
                    .foregroundColor(running ? Pal.green : Pal.yellow)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(verbatim: TimeText.hmShort(seconds))
                    .font(.pixel(9))
                    .foregroundColor(Pal.yellow)
                    .fixedSize()
            }
            .padding(.trailing, 44)
            .frame(height: 40)
            Rectangle()
                .fill(Pal.rowLine)
                .frame(height: 2)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Notlar: tek satırdan başlayıp uzayan, çok satırlı yazı alanı. Klavyedeki satır başı yeni satıra geçer;
/// yazarken NOTLAR'ın yanında çıkan BİTTİ klavyeyi kapatır (not yazdıkça kaydedilir).
struct NoteField: View {
    @EnvironmentObject var engine: StopwatchEngine
    let dayKey: String
    @State var text = ""
    @FocusState var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("NOTLAR")
                    .font(.pixel(8))
                    .foregroundColor(Pal.red)
                Spacer()
                if focused {
                    Button {
                        focused = false
                    } label: {
                        Text("BİTTİ")
                            .font(.pixel(8))
                            .foregroundColor(Pal.yellow)
                            .frame(height: 24)
                            .padding(.leading, 12)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Notu bitir, klavyeyi kapat")
                }
            }
            .frame(height: 24)
            TextField("", text: $text, axis: .vertical)
                .textFieldStyle(.plain)
                .font(.custom("VT323-Regular", fixedSize: 20))
                .foregroundColor(Color(rgb: 0xe8e8ff))
                .tint(Pal.yellow)
                .lineLimit(1...12)
                .focused($focused)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .frame(maxWidth: .infinity, minHeight: 34, alignment: .leading)
                .background(Color.black)
                .overlay(Rectangle().strokeBorder(Pal.rowLine, lineWidth: 2))
                .accessibilityLabel("Günün notu")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .pixelBox(EdgeInsets(top: 12, leading: 12, bottom: 12, trailing: 12))
        .onAppear {
            text = engine.note(dayKey)
        }
        .onChange(of: text) { _, newValue in
            if newValue.count > 2000 {
                text = String(newValue.prefix(2000))
                return
            }
            if newValue != engine.note(dayKey) {
                engine.setNote(dayKey, newValue)
            }
        }
    }
}

struct AddTimeButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                PixelArt(sprite: .plusS, unit: 2, tint: .white)
                Text("SÜRE EKLE")
                    .font(.pixel(9))
                    .foregroundColor(.white)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 44)
            .overlay(Rectangle().strokeBorder(Pal.grey, style: StrokeStyle(lineWidth: 3, dash: [9, 6])))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
