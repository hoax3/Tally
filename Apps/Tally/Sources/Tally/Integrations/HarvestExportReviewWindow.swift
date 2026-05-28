import AppKit
import SwiftUI
import TallyKit

@MainActor
final class HarvestExportReviewWindow: NSWindowController {
    convenience init(
        entries: [TimeEntry],
        projects: [HarvestProject],
        defaultProjectID: String,
        defaultTaskID: String,
        onExport: @escaping ([HarvestClient.PushPlan]) -> Void,
        onCancel: @escaping () -> Void
    ) {
        let view = HarvestExportReviewView(
            entries: entries,
            projects: projects,
            defaultProjectID: defaultProjectID,
            defaultTaskID: defaultTaskID,
            onExport: onExport,
            onCancel: onCancel
        )
        let hosting = NSHostingController(rootView: view)
        let window = NSWindow(contentViewController: hosting)
        window.title = "Export to Harvest"
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.setContentSize(NSSize(width: 640, height: 460))
        window.center()
        self.init(window: window)
    }

    func show() {
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}

struct HarvestExportReviewView: View {
    let entries: [TimeEntry]
    let projects: [HarvestProject]
    let defaultProjectID: String
    let defaultTaskID: String
    var onExport: ([HarvestClient.PushPlan]) -> Void
    var onCancel: () -> Void

    /// Per-entry project + task selections, keyed by entry id.
    @State private var selections: [UUID: Selection] = [:]

    private struct Selection: Equatable {
        var projectID: Int64?
        var taskID: Int64?
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            summary
            Divider()
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(entries) { entry in
                        rowView(for: entry)
                        Divider()
                    }
                }
            }
            footer
        }
        .background(Palette.background)
        .preferredColorScheme(.dark)
        .frame(minWidth: 600, minHeight: 480)
        .onAppear { applyDefaults() }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Review entries before export")
                    .font(.headline)
                    .foregroundStyle(Palette.body)
                Text("\(entries.count) \(entries.count == 1 ? "entry" : "entries"). Defaults applied; change any project / task per row.")
                    .font(.caption)
                    .foregroundStyle(Palette.bodyDim)
            }
            Spacer()
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
    }

    /// Live per-project + per-task totals that update as the user changes
    /// dropdowns. Gives a "where is this all going" view at a glance.
    private var summary: some View {
        let groups = projectGroups()
        let unassigned = entries.filter { (selections[$0.id]?.projectID) == nil }.count
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: "arrow.right.circle")
                    .font(.system(size: 11))
                    .foregroundStyle(Palette.accent)
                Text("Going to")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Palette.body)
                Spacer()
                if unassigned > 0 {
                    Text("\(unassigned) unassigned")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(Color.orange.opacity(0.85))
                }
            }
            if groups.isEmpty {
                Text("No projects selected yet.")
                    .font(.system(size: 11))
                    .foregroundStyle(Palette.bodyDim)
            } else {
                VStack(alignment: .leading, spacing: 3) {
                    ForEach(groups, id: \.projectID) { group in
                        summaryRow(group: group)
                    }
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.panel.opacity(0.5))
    }

    @ViewBuilder
    private func summaryRow(group: ProjectGroup) -> some View {
        let project = projects.first { $0.id == group.projectID }
        HStack(spacing: 6) {
            Circle()
                .fill(Palette.accent.opacity(0.6))
                .frame(width: 5, height: 5)
            Text(project.map { projectLabel($0) } ?? "Unknown project")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Palette.body)
            Text("·")
                .foregroundStyle(Palette.bodyFaint)
            Text(formatHours(group.totalHours))
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(Palette.bodyDim)
            ForEach(group.taskBreakdown, id: \.taskID) { tb in
                let taskName = project?.tasks.first(where: { $0.id == tb.taskID })?.name ?? "?"
                Text("· \(taskName) \(formatHours(tb.hours))")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(Palette.bodyFaint)
            }
            Spacer()
        }
    }

    // MARK: - Aggregation

    private struct ProjectGroup {
        let projectID: Int64
        let totalHours: Double
        let taskBreakdown: [TaskBreakdown]
    }

    private struct TaskBreakdown {
        let taskID: Int64
        let hours: Double
    }

    private func projectGroups() -> [ProjectGroup] {
        // Aggregate entries by their selected project id, then sub-aggregate
        // by task id within each project.
        var byProject: [Int64: [(entry: TimeEntry, taskID: Int64?)]] = [:]
        for entry in entries {
            guard let projID = selections[entry.id]?.projectID else { continue }
            let taskID = selections[entry.id]?.taskID
            byProject[projID, default: []].append((entry, taskID))
        }
        var groups: [ProjectGroup] = []
        for (projID, rows) in byProject {
            let totalHours = rows.reduce(0.0) { acc, row in
                acc + row.entry.hourEnd.timeIntervalSince(row.entry.hourStart) / 3600.0
            }
            var byTask: [Int64: Double] = [:]
            for row in rows {
                guard let tid = row.taskID else { continue }
                byTask[tid, default: 0] += row.entry.hourEnd.timeIntervalSince(row.entry.hourStart) / 3600.0
            }
            let breakdown = byTask
                .map { TaskBreakdown(taskID: $0.key, hours: $0.value) }
                .sorted { $0.hours > $1.hours }
            groups.append(ProjectGroup(
                projectID: projID,
                totalHours: totalHours,
                taskBreakdown: breakdown
            ))
        }
        // Sort projects by total hours descending so the biggest bucket
        // shows first.
        return groups.sorted { $0.totalHours > $1.totalHours }
    }

    private func formatHours(_ hours: Double) -> String {
        if hours == floor(hours) {
            return "\(Int(hours))h"
        }
        return String(format: "%.1fh", hours)
    }

    private var footer: some View {
        HStack {
            Spacer()
            Button("Cancel") { onCancel() }
                .keyboardShortcut(.escape, modifiers: [])
            Button(action: exportTapped) {
                Text("Export \(entries.count)")
            }
            .buttonStyle(.borderedProminent)
            .keyboardShortcut(.return, modifiers: [])
            .disabled(!allRowsComplete)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
    }

    @ViewBuilder
    private func rowView(for entry: TimeEntry) -> some View {
        let selection = selections[entry.id] ?? Selection()
        let selectedProject = projects.first { $0.id == selection.projectID }

        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(hourLabel(for: entry))
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(Palette.bodyFaint)
                Spacer()
            }
            Text(entry.description.isEmpty ? "(no description)" : entry.description)
                .font(.system(size: 13))
                .foregroundStyle(Palette.body)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 10) {
                Picker("", selection: projectBinding(for: entry.id)) {
                    Text("Pick project…").tag(Optional<Int64>.none)
                    ForEach(projects) { p in
                        Text(projectLabel(p)).tag(Optional(p.id))
                    }
                }
                .labelsHidden()
                .frame(maxWidth: 280)

                Picker("", selection: taskBinding(for: entry.id)) {
                    Text("Pick task…").tag(Optional<Int64>.none)
                    if let project = selectedProject {
                        ForEach(project.tasks) { t in
                            Text(t.name).tag(Optional(t.id))
                        }
                    }
                }
                .labelsHidden()
                .frame(maxWidth: 220)
                .disabled(selectedProject == nil)
                Spacer()
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
    }

    // MARK: - State helpers

    private func projectBinding(for id: UUID) -> Binding<Int64?> {
        Binding(
            get: { selections[id]?.projectID },
            set: { newValue in
                var current = selections[id] ?? Selection()
                current.projectID = newValue
                // If the user switches projects, the previously-selected task
                // probably no longer belongs to the new project — clear it.
                if let projID = newValue,
                   let project = projects.first(where: { $0.id == projID }),
                   !project.tasks.contains(where: { $0.id == current.taskID })
                {
                    current.taskID = project.tasks.first?.id
                }
                selections[id] = current
            }
        )
    }

    private func taskBinding(for id: UUID) -> Binding<Int64?> {
        Binding(
            get: { selections[id]?.taskID },
            set: { newValue in
                var current = selections[id] ?? Selection()
                current.taskID = newValue
                selections[id] = current
            }
        )
    }

    private var allRowsComplete: Bool {
        entries.allSatisfy {
            let s = selections[$0.id]
            return s?.projectID != nil && s?.taskID != nil
        }
    }

    private func applyDefaults() {
        let defaultProjID = Int64(defaultProjectID)
        let defaultTaskID = Int64(defaultTaskID)
        for entry in entries where selections[entry.id] == nil {
            // Validate that the default project/task actually exist in the
            // fetched set; if not, leave the row blank so the user picks.
            var sel = Selection()
            if let pid = defaultProjID, projects.contains(where: { $0.id == pid }) {
                sel.projectID = pid
                if let project = projects.first(where: { $0.id == pid }),
                   let tid = defaultTaskID,
                   project.tasks.contains(where: { $0.id == tid })
                {
                    sel.taskID = tid
                } else {
                    sel.taskID = projects.first(where: { $0.id == pid })?.tasks.first?.id
                }
            }
            selections[entry.id] = sel
        }
    }

    private func exportTapped() {
        var plans: [HarvestClient.PushPlan] = []
        for entry in entries {
            guard let sel = selections[entry.id],
                  let pid = sel.projectID,
                  let tid = sel.taskID,
                  let project = projects.first(where: { $0.id == pid }),
                  let task = project.tasks.first(where: { $0.id == tid })
            else { continue }
            plans.append(HarvestClient.PushPlan(
                entry: entry,
                projectID: pid,
                taskID: tid,
                projectName: projectLabel(project),
                taskName: task.name
            ))
        }
        onExport(plans)
    }

    private func projectLabel(_ p: HarvestProject) -> String {
        if let client = p.clientName, !client.isEmpty { return "\(client) — \(p.name)" }
        return p.name
    }

    private func hourLabel(for entry: TimeEntry) -> String {
        let f = DateFormatter()
        f.dateFormat = "h:mm a"
        return "\(f.string(from: entry.hourStart)) – \(f.string(from: entry.hourEnd))"
    }
}
