import LayoutSwitcherCore
import SwiftUI

/// Compact inline shortcut capture control supporting key combos, modifier chords, and single modifier taps.
struct ShortcutRecorderButton: View {
    let shortcut: KeyShortcut?
    let placeholder: String
    let isRecordingThis: Bool
    let onStartRecording: () -> Void
    let onCancelRecording: () -> Void
    let onClear: () -> Void

    var body: some View {
        HStack(spacing: 4) {
            Button(action: {
                if isRecordingThis {
                    onCancelRecording()
                } else {
                    onStartRecording()
                }
            }) {
                Text(buttonLabel)
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundColor(isRecordingThis ? .white : (shortcut == nil ? .secondary : .primary))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .frame(minWidth: 88)
                    .background(
                        RoundedRectangle(cornerRadius: 6)
                            .fill(isRecordingThis ? Color.accentColor : Color.secondary.opacity(0.14))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .strokeBorder(isRecordingThis ? Color.accentColor : Color.secondary.opacity(0.25), lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)

            if shortcut != nil && !isRecordingThis {
                Button(action: onClear) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
                .help("Очистити комбінацію")
            }
        }
    }

    private var buttonLabel: String {
        if isRecordingThis {
            return "Натисніть… (Esc)"
        }
        return shortcut?.displayString ?? placeholder
    }
}
