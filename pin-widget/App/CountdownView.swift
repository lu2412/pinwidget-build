// 倒计时设置页（v3.42 新增）：顶部组件预览，下面事件列表，
// 点按编辑、左滑删除、右上添加；置顶的那个显示在组件左边大数字。
import SwiftUI

struct CountdownView: View {
    @Binding var library: Library
    @State private var editing: CountdownEvent?
    @State private var adding = false

    var body: some View {
        List {
            Section { Preview(library: library) }
                .listRowInsets(EdgeInsets()).listRowBackground(Color.clear)

            Section {
                ForEach(library.events) { event in
                    Button { editing = event } label: { row(event) }
                        .foregroundStyle(Color.primary)
                }
                .onDelete { library.events.remove(atOffsets: $0) }
                Button("添加倒计时", systemImage: "plus") { adding = true }
            } footer: {
                Text("置顶的显示在组件左边大数字，其它排在右边。")
            }
        }
        .navigationTitle("倒计时")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $editing) { event in
            EditView(event: event, isNew: false) { save($0) } onDelete: { remove(event) }
        }
        .sheet(isPresented: $adding) {
            EditView(event: CountdownEvent(name: "", date: .now), isNew: true) { save($0) }
        }
    }

    private func row(_ event: CountdownEvent) -> some View {
        let days = event.days(from: .now)
        return HStack(spacing: 10) {
            if event.pinned {
                Image(systemName: "pin.fill").foregroundStyle(.orange)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(event.name)
                Text(event.dateText).font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 0) {
                Text(days > 0 ? "还有" : days < 0 ? "已经" : "就是")
                    .font(.caption).foregroundStyle(.secondary)
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text("\(abs(days))").font(.title2.bold()).monospacedDigit()
                        .foregroundStyle(Color.accentColor)
                    Text("天").font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }

    private func save(_ event: CountdownEvent) {
        var events = library.events
        if let i = events.firstIndex(where: { $0.id == event.id }) {
            events[i] = event
        } else {
            events.append(event)
        }
        if event.pinned { // 置顶只留一个
            for i in events.indices where events[i].id != event.id { events[i].pinned = false }
        }
        library.events = events
    }

    private func remove(_ event: CountdownEvent) {
        library.events.removeAll { $0.id == event.id }
    }

    private struct Preview: View {
        let library: Library
        var body: some View {
            CountdownFaceView(events: library.events, look: library.look)
                .padding(18)
                .frame(height: 168)
                .background {
                    if let bg = library.backgroundColor {
                        bg
                    } else {
                        LinearGradient(colors: [.indigo, .blue, .teal],
                                       startPoint: .topLeading, endPoint: .bottomTrailing)
                    }
                }
                .clipShape(.rect(cornerRadius: 34))
                .accessibilityLabel("倒计时小组件预览")
        }
    }

    private struct EditView: View {
        @State var event: CountdownEvent
        let isNew: Bool
        let onSave: (CountdownEvent) -> Void
        var onDelete: (() -> Void)?
        @Environment(\.dismiss) private var dismiss

        var body: some View {
            NavigationStack {
                Form {
                    TextField("名字", text: $event.name)
                    DatePicker("日期", selection: $event.date, displayedComponents: .date)
                    Toggle("置顶（组件左边大数字）", isOn: $event.pinned)
                    if !isNew {
                        Button("删除", role: .destructive) { onDelete?(); dismiss() }
                    }
                }
                .navigationTitle(isNew ? "添加倒计时" : "编辑倒计时")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("取消") { dismiss() }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("保存") {
                            event.name = event.name.trimmingCharacters(in: .whitespaces)
                            event.date = Calendar.current.startOfDay(for: event.date)
                            onSave(event)
                            dismiss()
                        }
                        .disabled(event.name.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
            }
            .presentationDetents([.medium])
        }
    }
}
