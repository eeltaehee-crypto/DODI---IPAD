import SwiftUI
import PencilKit

@MainActor
final class DrawingBoard: ObservableObject {
    let canvas = PKCanvasView()
    init() {
        canvas.backgroundColor = .clear
        canvas.isOpaque = false
        canvas.drawingPolicy = .anyInput
        canvas.overrideUserInterfaceStyle = .light
        canvas.isScrollEnabled = false
    }
    func clear() {
        let previous = canvas.drawing
        canvas.undoManager?.registerUndo(withTarget: self) { board in board.restore(previous) }
        canvas.drawing = PKDrawing()
    }
    private func restore(_ drawing: PKDrawing) {
        let previous = canvas.drawing
        canvas.undoManager?.registerUndo(withTarget: self) { board in board.restore(previous) }
        canvas.drawing = drawing
    }
}

@MainActor
struct DrawView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @StateObject private var board = DrawingBoard()
    @State private var color = Color.purple
    @State private var width = 12.0
    @State private var erasing = false
    @State private var name = ""
    @State private var confirmClear = false
    @State private var confirmLeave = false
    let colors: [Color] = [.purple, .pink, .red, .orange, .yellow, .green, .blue, .black, .white]

    var body: some View {
        VStack(spacing: 14) {
            HStack {
                TextField("친구 이름", text: $name).textFieldStyle(.roundedBorder).frame(maxWidth: 280)
                ForEach(colors.indices, id: \.self) { index in
                    Button { color = colors[index]; erasing = false } label: {
                        Circle().fill(colors[index]).frame(width: 36, height: 36)
                            .overlay(Circle().stroke(.gray, lineWidth: 1)).padding(4)
                    }.accessibilityLabel("색상 \(index + 1)")
                }
                ColorPicker("색", selection: $color, supportsOpacity: false).labelsHidden()
            }
            HStack {
                Text("브러시")
                Slider(value: $width, in: 2...40).frame(maxWidth: 180)
                Toggle("지우개", isOn: $erasing).toggleStyle(.button)
                Button("실행 취소") { board.canvas.undoManager?.undo() }
                Button("다시 실행") { board.canvas.undoManager?.redo() }
                Button("전체 지우기", role: .destructive) { confirmClear = true }
                Spacer()
                Button("친구 저장") {
                    if store.save(drawing: board.canvas.drawing, name: name) { dismiss() }
                }.buttonStyle(.borderedProminent)
            }.buttonStyle(.bordered)
            CanvasHost(board: board, color: color, width: width, erasing: erasing)
                .background(.white, in: RoundedRectangle(cornerRadius: 22))
                .clipShape(RoundedRectangle(cornerRadius: 22))
                .overlay(RoundedRectangle(cornerRadius: 22).stroke(.purple.opacity(0.3), lineWidth: 3))
            Text("손가락이나 Apple Pencil로 나만의 친구를 그려 주세요.").foregroundStyle(.secondary)
        }
        .padding(20).background(Color(red: 1, green: 0.97, blue: 0.90))
        .navigationTitle("DIDI DRAW").navigationBarBackButtonHidden()
        .toolbar { ToolbarItem(placement: .cancellationAction) {
            Button("뒤로") { if board.canvas.drawing.strokes.isEmpty { dismiss() } else { confirmLeave = true } }
        } }
        .confirmationDialog("그림을 모두 지울까요? 실행 취소로 복구할 수 있어요.", isPresented: $confirmClear) {
            Button("지우기", role: .destructive) { board.clear() }
        }
        .confirmationDialog("저장하지 않은 그림을 닫을까요?", isPresented: $confirmLeave) {
            Button("저장하지 않고 닫기", role: .destructive) { dismiss() }
        }
    }
}

@MainActor
private struct CanvasHost: UIViewRepresentable {
    @ObservedObject var board: DrawingBoard
    let color: Color
    let width: Double
    let erasing: Bool
    func makeUIView(context: Context) -> PKCanvasView { board.canvas }
    func updateUIView(_ view: PKCanvasView, context: Context) {
        view.tool = erasing ? PKEraserTool(.bitmap) : PKInkingTool(.pen, color: UIColor(color), width: width)
    }
}
