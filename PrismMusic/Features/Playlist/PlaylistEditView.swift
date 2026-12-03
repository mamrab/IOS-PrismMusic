import SwiftUI

struct PlaylistEditView: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss

    let playlist: Album
    var onSave: (Album) -> Void
    var onDelete: (() -> Void)? = nil

    @State private var name: String = ""
    @State private var description: String = ""
    @State private var coverUrl: String = ""
    @State private var isSaving = false
    @State private var isShowingDeleteAlert = false

    init(playlist: Album, onSave: @escaping (Album) -> Void, onDelete: (() -> Void)? = nil) {
        self.playlist = playlist
        self.onSave = onSave
        self.onDelete = onDelete
        _name = State(initialValue: playlist.title)
        _description = State(initialValue: playlist.artist)
        _coverUrl = State(initialValue: playlist.cover?.absoluteString ?? "")
    }

    private var isNameEmpty: Bool {
        name.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.Palette.background
                    .ignoresSafeArea()

                VStack(alignment: .leading, spacing: 24) {
                    Text("Редактировать плейлист")
                        .font(Theme.Typography.title)
                        .foregroundStyle(Theme.Palette.textPrimary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 16)

                    VStack(spacing: 16) {
                        field(title: "Название") {
                            TextField("Название плейлиста", text: $name)
                        }

                        field(title: "Описание") {
                            TextField("Необязательно", text: $description)
                        }

                        field(title: "Ссылка на обложку") {
                            TextField("https://…", text: $coverUrl)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .keyboardType(.URL)
                        }
                    }

                    Spacer()

                    VStack(spacing: 8) {
                        Button {
                            savePlaylist()
                        } label: {
                            ZStack {
                                if isSaving {
                                    ProgressView()
                                        .tint(Theme.Palette.background)
                                } else {
                                    Text("Сохранить")
                                        .font(.system(size: 15, weight: .semibold))
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                            .foregroundStyle(Theme.Palette.background)
                            .background(Capsule().fill(Theme.Palette.textPrimary))
                            .opacity(isNameEmpty ? 0.5 : 1)
                        }
                        .buttonStyle(PressableStyle())
                        .disabled(isNameEmpty || isSaving)

                        if onDelete != nil {
                            Button {
                                isShowingDeleteAlert = true
                            } label: {
                                Text("Удалить плейлист")
                                    .font(.system(size: 15, weight: .medium))
                                    .foregroundStyle(Theme.Palette.destructive)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 48)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(PressableStyle())
                            .disabled(isSaving)
                        }
                    }
                    .padding(.bottom, 24)
                }
                .padding(.horizontal, Theme.Layout.screenInset + 4)
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Отмена") {
                        dismiss()
                    }
                    .foregroundStyle(Theme.Palette.textPrimary)
                }
            }
            .alert("Удалить плейлист?", isPresented: $isShowingDeleteAlert) {
                Button("Удалить", role: .destructive) {
                    deletePlaylist()
                }
                Button("Отмена", role: .cancel) {}
            } message: {
                Text("Это нельзя отменить.")
            }
        }
    }

    private func field<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.Palette.textSecondary)
            content()
                .font(Theme.Typography.body)
                .padding(.horizontal, 12)
                .frame(height: 44)
                .background(
                    RoundedRectangle(cornerRadius: Theme.Layout.cornerMedium, style: .continuous)
                        .fill(Theme.Palette.surface)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.Layout.cornerMedium, style: .continuous)
                        .strokeBorder(Theme.Palette.border, lineWidth: 0.5)
                )
                .foregroundStyle(Theme.Palette.textPrimary)
                .tint(Theme.Palette.textPrimary)
        }
    }

    private func savePlaylist() {
        isSaving = true
        Task {
            let updatedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
            let updatedDesc = description.trimmingCharacters(in: .whitespacesAndNewlines)
            let updatedCover = coverUrl.trimmingCharacters(in: .whitespacesAndNewlines)
            
            if let updated = await app.library.updatePlaylist(
                playlistId: playlist.id,
                name: updatedName,
                description: updatedDesc,
                coverUrl: updatedCover
            ) {
                onSave(updated)
                dismiss()
            } else {
                NoticeCenter.shared.show("Не удалось сохранить плейлист", isError: true)
            }
            isSaving = false
        }
    }

    private func deletePlaylist() {
        guard let onDelete else { return }
        Task {
            await app.library.deletePlaylist(playlist)
            onDelete()
            dismiss()
        }
    }
}
