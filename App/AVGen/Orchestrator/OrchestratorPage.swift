import RemoteCore
import SwiftUI

/// Writing to the orchestrator (handoff section 7.6, screens/6).
struct OrchestratorPage: View {
    let model: MacsModel

    var body: some View {
        if let can = model.readOut.can {
            if can.contains(.prompt) {
                // Once a second: the time that is left, and the end of it.
                TimelineView(.periodic(from: .now, by: 1)) { _ in
                    if let left = model.writingTimeLeft(at: .now), let conversation = model.readOut.conversation {
                        OpenPage(model: model, writing: model.writing, conversation: conversation, left: left)
                    } else {
                        LockedPage(model: model, writing: model.writing)
                    }
                }
            } else {
                PermissionOff(name: "Write to the orchestrator", symbol: "sparkles", kind: model.kind)
            }
        } else {
            Color.clear
        }
    }
}

private struct LockedPage: View {
    let model: MacsModel, writing: Writing

    var body: some View {
        if !model.canLook {
            NoLook(model: model, what: "Write to the orchestrator")
        } else if writing.needsPairing {
            PairAgain(model: model)
        } else {
            CenteredPage {
                PageNotice(model: model)
                Image(systemName: model.biometry.symbol).font(.system(size: 40)).foregroundStyle(Color.avgen.textMuted).accessibilityHidden(true)
                PageTitle("Locked")
                Button("Unlock with \(model.biometry.name)") { Task { await writing.unlock() } }
                    .buttonStyle(.avgenPrimary).centerButtonWidth().disabled(writing.isUnlocking || model.liveness != .live)
                if let why = writing.why { Text(why).foregroundStyle(Color.avgen.warning).multilineTextAlignment(.center) }
            }
        }
    }
}

extension Biometry {
    var symbol: String {
        switch self {
        case .faceID: "faceid"
        case .touchID: "touchid"
        }
    }
}

/// Not in the kit (issue K38): this device has neither Face ID nor Touch ID, none is set up, or AV Gen may not use it.
struct NoLook: View {
    let model: MacsModel, what: String
    var body: some View {
        WordsPage(symbol: model.biometry.symbol, title: "\(model.biometry.name) isn't available", text: "AV Gen can't use \(model.biometry.name) on this \(model.kind.name(typed: "")). \(what) at the Mac.")
    }
}

/// Not in the kit (issue K38): the key that Face ID or Touch ID guards is gone, or was never made. Everything else still works.
struct PairAgain: View {
    let model: MacsModel
    var body: some View {
        CenteredPage {
            Image(systemName: model.biometry.symbol).font(.system(size: 40)).foregroundStyle(Color.avgen.textMuted).accessibilityHidden(true)
            VStack(spacing: AVGenSpace.card) {
                PageTitle("Pair this \(model.kind.name(typed: "")) again")
                Text("\(model.biometry.name) has changed, or wasn't used when this \(model.kind.name(typed: "")) was paired. Until you pair it again, writing and approving don't work. Everything else does.")
                    .foregroundStyle(Color.avgen.textMuted).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            }
            Button { model.add(by: .camera) } label: { Label("Scan a new code", systemImage: "qrcode") }.buttonStyle(.avgenPrimary).centerButtonWidth()
        }
    }
}

private struct OpenPage: View {
    let model: MacsModel
    @Bindable var writing: Writing
    let conversation: Conversation, left: Double
    @Environment(\.dynamicTypeSize) private var textSize

    /// What the person writes answers a question that takes words.
    private var question: Conversation.Question? { conversation.question.flatMap { $0.takesWords && !$0.isForTheMac ? $0 : nil } }

    var body: some View {
        VStack(spacing: 0) {
            top
            ScrollView {
                VStack(alignment: .leading, spacing: AVGenSpace.card) {
                    PageNotice(model: model, more: writing.why)
                    ForEach(conversation.entries) { EntryView(model: model, entry: $0) }
                    if conversation.isWorking { working }
                    if let question = conversation.question { QuestionCard(writing: writing, question: question, isLive: model.liveness == .live) }
                }
                .padding(.horizontal, AVGenSpace.card).padding(.bottom, AVGenSpace.card)
                .frame(maxWidth: 700).frame(maxWidth: .infinity)
            }
            .defaultScrollAnchor(.bottom, for: .initialOffset).defaultScrollAnchor(.bottom, for: .sizeChanges)
            .scrollDismissesKeyboard(.interactively).scrollBounceBehavior(.basedOnSize)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { BottomBar { field } }
    }

    private var top: some View {
        HStack(spacing: AVGenSpace.group) {
            HStack(spacing: AVGenSpace.group) {
                Image(systemName: model.biometry.symbol)
                Text("Open for")
                Text(ShowTime.left(left)).font(.avgen.value)
            }
            .font(.avgen.caption).foregroundStyle(Color.avgen.textMuted)
            .accessibilityElement(children: .ignore).accessibilityLabel("Open for").accessibilityValue(ShowTime.left(left)).accessibilityAddTraits(.updatesFrequently)
            Spacer(minLength: 0)
            Button("Lock", action: writing.lock).foregroundStyle(Color.avgen.textMuted).frame(minWidth: AVGenSpace.touch, minHeight: AVGenSpace.touch)
        }
        .padding(.horizontal, AVGenSpace.card).padding(.vertical, AVGenSpace.grid)
        .frame(maxWidth: 700).frame(maxWidth: .infinity)
        // Always in view, as the header is.
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }

    /// Not drawn (kit issue K39).
    private var working: some View {
        HStack(spacing: AVGenSpace.group) {
            ProgressView()
            Text("Working").foregroundStyle(Color.avgen.textMuted)
            Spacer(minLength: 0)
            Button("Stop") { Task { await writing.stopTheOrchestrator() } }.buttonStyle(.avgen).fixedSize().disabled(model.liveness != .live).accessibilityLabel("Stop the orchestrator")
        }
    }

    private var field: some View {
        VStack(alignment: .leading, spacing: AVGenSpace.grid) {
            if writing.isTooLong {
                Text("At most \(Writing.longest.formatted()) characters. This has \(writing.text.unicodeScalars.count.formatted()).").font(.avgen.caption).foregroundStyle(Color.avgen.warning)
                    .padding(.horizontal, AVGenSpace.card)
            }
            HStack(alignment: .bottom, spacing: AVGenSpace.group) {
                TextField("Message the orchestrator", text: $writing.text, prompt: Text("Message the orchestrator").foregroundStyle(Color.avgen.textMuted), axis: .vertical)
                    .lineLimit(1 ... (textSize.isAccessibilitySize ? 3 : 6))
                    .padding(.vertical, AVGenSpace.inset)
                Button(action: send) {
                    Image(systemName: "paperplane").font(.system(size: 20)).foregroundStyle(Color.avgen.onPrimary)
                        .frame(width: AVGenSpace.touch, height: AVGenSpace.touch).background(Color.avgen.primary, in: .circle)
                }
                .buttonStyle(.plain).opacity(writing.canSend ? 1 : 0.5).disabled(!writing.canSend).accessibilityLabel("Send")
            }
            .padding(.leading, AVGenSpace.section).padding(.trailing, AVGenSpace.grid).padding(.vertical, AVGenSpace.grid)
            .background(Color.avgen.control, in: .rect(cornerRadius: 26)).overlay { RoundedRectangle(cornerRadius: 26).stroke(Color.avgen.border) }
        }
        .frame(maxWidth: 700 - 2 * AVGenSpace.card).padding(.horizontal, AVGenSpace.card).padding(.vertical, AVGenSpace.group)
    }

    private func send() {
        Task { if let question { await writing.answerInWords(question) } else { await writing.send() } }
    }
}

private struct EntryView: View {
    let model: MacsModel, entry: Conversation.Entry

    var body: some View {
        if entry.writer == .you { words.padding(AVGenSpace.card).modifier(Card()) } else { words }
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: AVGenSpace.grid) {
            HStack(spacing: AVGenSpace.group) {
                Image(systemName: symbol).foregroundStyle(entry.writer == .orchestrator ? Color.avgen.agent : Color.avgen.text)
                Text(name).font(.avgen.bodyStrong)
                Spacer(minLength: 0)
                if let age = entry.time.flatMap({ model.age(of: $0, at: .now) }) { Text(ShowTime.age(age)).font(.avgen.caption).foregroundStyle(Color.avgen.textMuted) }
            }
            Text(verbatim: entry.text).fixedSize(horizontal: false, vertical: true)
            // Not in the kit (issue K40).
            if entry.isCut { Text("The rest is at the Mac.").font(.avgen.caption).foregroundStyle(Color.avgen.textMuted) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var symbol: String {
        switch entry.writer {
        case .you: "person"
        case .orchestrator, .agent: "sparkles"
        case .program: "message"
        }
    }

    private var name: String {
        switch entry.writer {
        case .you: "You"
        case .orchestrator: "Orchestrator"
        // Not drawn (kit issue K40).
        case .agent: entry.name ?? "Agent"
        case .program: entry.name ?? "Program"
        }
    }
}

private struct QuestionCard: View {
    let writing: Writing, question: Conversation.Question, isLive: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: AVGenSpace.inset) {
            VStack(alignment: .leading, spacing: AVGenSpace.grid) {
                HStack(spacing: AVGenSpace.group) {
                    Image(systemName: "questionmark.circle").foregroundStyle(Color.avgen.warning).accessibilityHidden(true)
                    Text("The orchestrator asks").font(.avgen.bodyStrong).accessibilityAddTraits(.isHeader)
                }
                Text(verbatim: question.text).fixedSize(horizontal: false, vertical: true)
            }
            if question.isForTheMac { atTheMac } else {
                ForEach(question.options) { option in
                    if option.isForTheMac {
                        VStack(alignment: .leading, spacing: AVGenSpace.grid) {
                            Text(verbatim: option.text)
                            atTheMac
                        }
                        .accessibilityElement(children: .combine)
                    } else {
                        Button { Task { await writing.answer(question, with: option) } } label: { Text(verbatim: option.text).multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading) }
                            .buttonStyle(.avgen).disabled(!isLive || writing.answering != nil)
                    }
                }
            }
        }
        .padding(AVGenSpace.card).frame(maxWidth: .infinity, alignment: .leading).modifier(Card())
    }

    private var atTheMac: some View {
        Label("Answer this one at the Mac", systemImage: "desktopcomputer").foregroundStyle(Color.avgen.textMuted).accessibilityElement(children: .combine)
    }
}
