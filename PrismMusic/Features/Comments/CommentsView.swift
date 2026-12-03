//
//  CommentsView.swift
//  PrismMusic
//
//  Comments, same as the web `comments-section.tsx`:
//   - profile wall comments and track comments in the player
//   - composer limited to 500 characters
//   - delete for the author, the wall owner or an admin
//   - role badge, avatar, relative time
//   - two variants: `.card` (profile page) and `.overlay` (now playing panel)
//

import SwiftUI

struct CommentsView: View {
    @Environment(AppState.self) private var app

    enum Kind {
        case profile, track
    }

    enum Variant {
        case card, overlay
    }

    let kind: Kind
    let targetId: String
    let profileOwnerId: String?
    let variant: Variant

    @State private var comments: [CommentItem] = []
    @State private var total = 0
    @State private var isLoading = false
    @State private var draft = ""
    @State private var isSending = false
    @State private var deletingCommentId: String?

    private let maxContentLength = 500

    init(kind: Kind, targetId: String, profileOwnerId: String? = nil, variant: Variant = .card) {
        self.kind = kind
        self.targetId = targetId
        self.profileOwnerId = profileOwnerId
        self.variant = variant
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Comment Composer
            if app.settings.isLoggedIn {
                composerSection
            } else {
                HStack {
                    Spacer()
                    Text("Войдите, чтобы оставлять комментарии")
                        .font(Theme.Typography.secondary)
                        .foregroundStyle(Theme.Palette.textSecondary)
                        .multilineTextAlignment(.center)
                    Spacer()
                }
                .padding(.vertical, 12)
            }

            // Comments List
            if isLoading {
                HStack {
                    Spacer()
                    ProgressView()
                        .tint(Theme.Palette.textSecondary)
                    Spacer()
                }
                .padding(.vertical, 24)
            } else if comments.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "bubble.left.and.bubble.right")
                        .font(.system(size: 24))
                        .foregroundStyle(Theme.Palette.textSecondary)

                    Text("Комментариев пока нет")
                        .font(Theme.Typography.secondary)
                        .foregroundStyle(Theme.Palette.textSecondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 28)
            } else {
                VStack(spacing: 12) {
                    ForEach(comments) { comment in
                        commentRow(comment)
                    }
                    
                    if total > comments.count {
                        Text("Показано \(comments.count) из \(total)")
                            .font(.system(size: 12).monospacedDigit())
                            .foregroundStyle(Theme.Palette.textTertiary)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.top, 4)
                    }
                }
            }
        }
        .task(id: targetId) {
            await loadComments()
        }
    }

    // MARK: - Composer

    private var composerSection: some View {
        HStack(alignment: .top, spacing: 10) {
            // User Avatar
            userAvatar(urlStr: app.profile.stats?.avatarUrl)
            
            VStack(alignment: .leading, spacing: 6) {
                ZStack(alignment: .bottomTrailing) {
                    TextField(kind == .profile ? "Комментарий в профиле…" : "Что думаете об этом треке?", text: $draft, axis: .vertical)
                        .font(.system(size: 14))
                        .foregroundStyle(Theme.Palette.textPrimary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .padding(.bottom, 22) // Space for count
                        .background(
                            RoundedRectangle(cornerRadius: Theme.Layout.cornerMedium, style: .continuous)
                                .fill(Theme.Palette.surface)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: Theme.Layout.cornerMedium, style: .continuous)
                                .strokeBorder(Theme.Palette.border, lineWidth: 0.5)
                        )
                        .onChange(of: draft) { _, newValue in
                            if newValue.count > maxContentLength {
                                draft = String(newValue.prefix(maxContentLength))
                            }
                        }
                    
                    // Character count
                    Text("\(draft.count)/\(maxContentLength)")
                        .font(.system(size: 10).monospacedDigit())
                        .foregroundStyle(Theme.Palette.textTertiary)
                        .padding(.trailing, 10)
                        .padding(.bottom, 6)
                }
                
                // Submit Button
                HStack {
                    Spacer()
                    
                    Button {
                        submitComment()
                    } label: {
                        HStack(spacing: 6) {
                            if isSending {
                                ProgressView()
                                    .controlSize(.mini)
                                    .tint(Theme.Palette.background)
                            } else {
                                Image(systemName: "paperplane.fill")
                                    .font(.system(size: 11))
                            }
                            Text("Отправить")
                                .font(.system(size: 13, weight: .semibold))
                        }
                        .foregroundStyle(Theme.Palette.background)
                        .padding(.horizontal, 16)
                        .frame(height: 32)
                        .background(Capsule().fill(Theme.Palette.textPrimary))
                    }
                    .buttonStyle(PressableStyle())
                    .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isSending)
                    .opacity(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isSending ? 0.4 : 1)
                }
            }
        }
    }

    // MARK: - Comment Row

    private func commentRow(_ comment: CommentItem) -> some View {
        HStack(alignment: .top, spacing: 12) {
            // Author Avatar
            userAvatar(urlStr: comment.author.avatarUrl)

            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .center, spacing: 6) {
                    Text(comment.author.username)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.Palette.textPrimary)
                        .lineLimit(1)

                    if let role = comment.author.role, role != "user" {
                        let isPremium = role == "premium"
                        Text(isPremium ? "plus" : role.lowercased())
                            .font(.system(size: 9, weight: .medium, design: .monospaced))
                            .foregroundStyle(isPremium ? Color.yellow : Theme.Palette.background)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(
                                Capsule().fill(isPremium ? Color.yellow.opacity(0.15) : Theme.Palette.textPrimary)
                            )
                            .overlay(
                                Capsule().strokeBorder(isPremium ? Color.yellow.opacity(0.3) : Color.clear, lineWidth: 0.5)
                            )
                    }

                    Text(formatRelativeTime(comment.createdAt))
                        .font(.system(size: 10))
                        .foregroundStyle(Theme.Palette.textTertiary)
                }

                Text(comment.content)
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.Palette.textPrimary.opacity(0.85))
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer()

            // Trash moderator delete button
            if canDelete(comment) {
                Button {
                    deleteComment(comment)
                } label: {
                    ZStack {
                        if deletingCommentId == comment.id {
                            ProgressView()
                                .controlSize(.mini)
                                .tint(Theme.Palette.textSecondary)
                        } else {
                            Image(systemName: "trash")
                                .font(.system(size: 12))
                        }
                    }
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
                }
                .foregroundStyle(Theme.Palette.textTertiary)
                .buttonStyle(.plain)
                .hoverEffect(.highlight)
                .accessibilityLabel("Удалить комментарий")
            }
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 6)
    }

    @ViewBuilder
    private func userAvatar(urlStr: String?) -> some View {
        ZStack {
            if let url = MediaURL.resolve(string: urlStr) {
                CachedAsyncImage(url: url) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else {
                        Theme.Palette.surface
                    }
                }
            } else {
                Theme.Palette.surfaceElevated
                    .overlay(
                        Image(systemName: "person.fill")
                            .font(.system(size: 14))
                            .foregroundStyle(Theme.Palette.textTertiary)
                    )
            }
        }
        .frame(width: 32, height: 32)
        .clipShape(Circle())
        .overlay(Circle().strokeBorder(Theme.Palette.border, lineWidth: 0.5))
    }

    // MARK: - Logic Helpers

    private func canDelete(_ comment: CommentItem) -> Bool {
        guard app.settings.isLoggedIn else { return false }
        let currentUserId = app.settings.userId
        
        // 1. Author of the comment
        if comment.author.id == currentUserId { return true }
        // 2. Owner of the profile wall (Steam-style moderation)
        if kind == .profile && profileOwnerId == currentUserId { return true }
        // 3. Admin user role
        if app.settings.role == "admin" { return true }
        
        return false
    }

    private func loadComments() async {
        isLoading = true
        do {
            let res = try await app.api.fetchComments(
                profileUserId: kind == .profile ? targetId : nil,
                trackId: kind == .track ? targetId : nil
            )
            self.comments = res.comments
            self.total = res.total
        } catch {
            print("[CommentsView] Failed to load comments: \(error)")
        }
        isLoading = false
    }

    private func submitComment() {
        let content = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !content.isEmpty, isSending == false else { return }
        isSending = true
        
        Task {
            do {
                let comment = try await app.api.postComment(
                    authorId: app.settings.userId,
                    content: content,
                    profileUserId: kind == .profile ? targetId : nil,
                    trackId: kind == .track ? targetId : nil
                )
                withAnimation {
                    self.comments.insert(comment, at: 0)
                    self.total += 1
                    self.draft = ""
                }
            } catch {
                print("[CommentsView] Failed to post comment: \(error)")
                NoticeCenter.shared.show("Не удалось отправить комментарий", isError: true)
            }
            isSending = false
        }
    }

    private func deleteComment(_ comment: CommentItem) {
        guard deletingCommentId == nil else { return }
        deletingCommentId = comment.id
        
        Task {
            do {
                try await app.api.deleteComment(commentId: comment.id, userId: app.settings.userId)
                withAnimation {
                    self.comments.removeAll { $0.id == comment.id }
                    self.total = max(0, self.total - 1)
                }
            } catch {
                print("[CommentsView] Failed to delete comment: \(error)")
                NoticeCenter.shared.show("Не удалось удалить комментарий", isError: true)
            }
            deletingCommentId = nil
        }
    }

    private func formatRelativeTime(_ dateStr: String) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        guard let date = formatter.date(from: dateStr) else { return "недавно" }
        
        let diff = Date().timeIntervalSince(date)
        let minutes = Int(diff / 60)
        if minutes < 1 { return "только что" }
        if minutes < 60 { return "\(minutes) мин назад" }
        let hours = minutes / 60
        if hours < 24 { return "\(hours) ч назад" }
        let days = hours / 24
        if days < 7 { return "\(days) дн назад" }
        
        let outFormatter = DateFormatter()
        outFormatter.locale = Locale(identifier: "ru_RU")
        outFormatter.dateFormat = "d MMM yyyy"
        return outFormatter.string(from: date)
    }
}
