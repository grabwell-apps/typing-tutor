import TypingTutorCore
import SwiftUI

/// The Reading course's book: progress, "Continue", and every chapter with the pages typed so far.
struct BookPanel: View {
    @Environment(\.theme) private var theme
    @Environment(AppModel.self) private var model
    @Environment(DataStore.self) private var store
    let book: Book

    var body: some View {
        let total = book.pageCount
        let read = store.pagesRead(of: book)
        // The title, progress and Continue button stay put; only the chapter list scrolls, as a list.
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Book").font(.system(size: 13, weight: .semibold)).foregroundStyle(theme.accent)
                Text(verbatim: book.title).font(.system(size: 22, weight: .bold)).foregroundStyle(theme.palette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text("\(book.author), \(String(book.year)) · public domain")
                    .font(.system(size: 13)).foregroundStyle(theme.palette.textSecondary)
                Text("Type a classic page by page. A page is about \(BookChapter.pageWords) words, and Grabwell Typing Tutor remembers where you stopped.")
                    .font(.system(size: 14)).foregroundStyle(theme.palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(alignment: .leading, spacing: 6) {
                ProgressView(value: Double(read), total: Double(max(total, 1))).tint(theme.accent)
                Text("\(read) of \(total) pages typed").font(.system(size: 12)).foregroundStyle(theme.palette.textSecondary)
            }

            if let next = store.nextPage(of: book) {
                Button {
                    model.startBookPage(book, next)
                } label: {
                    Label(read == 0 ? String(localized: "Start reading")
                                    : String(localized: "Continue: chapter \(next.chapter + 1), page \(next.page + 1)"),
                          systemImage: "play.fill")
                }
                .buttonStyle(AccentButtonStyle())
            } else {
                Label("You have typed the whole book.", systemImage: "checkmark.seal.fill")
                    .font(.system(size: 14, weight: .medium)).foregroundStyle(theme.palette.success)
            }

            ScrollView {
                VStack(spacing: 6) {
                    ForEach(Array(book.chapters.enumerated()), id: \.offset) { index, chapter in
                        ChapterRow(book: book, index: index, chapter: chapter)
                    }
                }
            }
            .frame(minHeight: 120, maxHeight: .infinity)
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(theme.palette.panel, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(theme.palette.panelStroke))
    }
}

private struct ChapterRow: View {
    @Environment(\.theme) private var theme
    @Environment(AppModel.self) private var model
    @Environment(DataStore.self) private var store
    let book: Book
    let index: Int
    let chapter: BookChapter
    @Local private var hovering = false

    var body: some View {
        let read = store.pagesRead(chapter: index, of: book)
        let pages = chapter.pages.count
        Button {
            // The first page not typed yet, or the start of a finished chapter.
            let page = chapter.pages.indices.first { !store.isRead(BookPage(chapter: index, page: $0), of: book) } ?? 0
            model.startBookPage(book, BookPage(chapter: index, page: page))
        } label: {
            HStack(spacing: 12) {
                Image(systemName: read == pages ? "checkmark.circle.fill" : "text.book.closed")
                    .font(.system(size: 16))
                    .foregroundStyle(read == pages ? theme.palette.success : theme.accent)
                    .frame(width: 24)
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: "\(index + 1). \(chapter.title)").font(.system(size: 14, weight: .medium))
                        .foregroundStyle(theme.palette.textPrimary)
                    Text("\(read) of \(pages) pages").font(.system(size: 12)).foregroundStyle(theme.palette.textSecondary)
                }
                Spacer()
                Text(read == 0 ? "Start" : read == pages ? "Again" : "Continue")
                    .font(.system(size: 13, weight: .semibold)).foregroundStyle(theme.accent)
                Image(systemName: "chevron.forward").font(.system(size: 12, weight: .semibold)).foregroundStyle(theme.palette.textSecondary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(hovering ? theme.accent.opacity(0.08) : theme.palette.raised))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}
