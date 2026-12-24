import FreeBudsKit

/// Localized names for what a Huawei headset reports, matching the wording of
/// Huawei's own app.
private func t(_ zh: String, _ en: String) -> String { Localization.shared.t(zh, en) }

extension NoiseControl {
    var title: String {
        switch mode {
        case .off: return t("降噪已关闭", "Noise control off")
        case .cancellation: return t("降噪", "Noise cancellation")
        case .awareness: return t("透传", "Awareness")
        }
    }

    var detailTitle: String? {
        switch detail {
        case .cozy: return t("轻度", "Cozy")
        case .general: return t("均衡", "General")
        case .ultra: return t("深度", "Ultra")
        case .dynamic: return t("智慧动态", "Dynamic")
        case .voiceBoost: return t("人声增强", "Voice boost")
        case .adaptive: return t("自适应", "Adaptive")
        case nil: return nil
        }
    }

    var symbol: String {
        switch mode {
        case .off: return "ear"
        case .cancellation: return "ear.and.waveform"
        case .awareness: return "person.wave.2.fill"
        }
    }
}

extension FreeBudsHost {
    var title: String { name.isEmpty ? t("另一台设备", "Another device") : name }
}

extension GestureSetting.Gesture {
    var title: String {
        switch self {
        case .pinch: return t("捏一下", "Pinch once")
        case .doublePinch: return t("捏两下", "Pinch twice")
        case .triplePinch: return t("捏三下", "Pinch 3 times")
        case .pinchHold: return t("长捏", "Pinch and hold")
        case .doubleTap: return t("双击", "Double-tap")
        case .tripleTap: return t("三击", "Triple-tap")
        case .longPress: return t("长按", "Press and hold")
        case .swipe: return t("上下滑动", "Swipe")
        }
    }
}

extension GestureSetting.Action {
    var title: String {
        switch self {
        case .off: return t("无操作", "Off")
        case .playPause: return t("播放 / 暂停", "Play / pause")
        case .next: return t("下一首", "Next track")
        case .previous: return t("上一首", "Previous track")
        case .assistant: return t("语音助手", "Voice assistant")
        case .noiseControl: return t("切换降噪", "Noise control")
        case .volume: return t("调节音量", "Volume")
        case .volumeUp: return t("音量 +", "Volume up")
        case .volumeDown: return t("音量 −", "Volume down")
        }
    }
}

extension GestureSetting {
    /// `["切换降噪"]`, or `["左 切换降噪", "右 语音助手"]` when the sides differ.
    var actionTitles: [String] {
        if let left, left == right { return [left.title] }
        return [left.map { t("左", "L") + " " + $0.title }, right.map { t("右", "R") + " " + $0.title }]
            .compactMap { $0 }
    }
}

extension Array where Element == GestureSetting {
    /// One line for the connect card: the two most useful gestures the headset
    /// itself reported (so no factory defaults), skipping ones that do nothing.
    var cardHint: String? {
        let preferred: [GestureSetting.Gesture] = [.pinchHold, .longPress, .swipe, .doubleTap, .tripleTap]
        let useful = preferred
            .compactMap { wanted in first { $0.gesture == wanted } }
            .filter { !($0.left ?? .off == .off && $0.right ?? .off == .off) }
        guard !useful.isEmpty else { return nil }
        return Self.cardHint(useful.prefix(2).map { ($0.gesture, $0.actionTitles.joined(separator: " · ")) })
    }

    /// For previewing the card without a headset.
    static var cardHintSample: String {
        cardHint([(.pinchHold, GestureSetting.Action.noiseControl.title),
                  (.swipe, GestureSetting.Action.volume.title)])
    }

    private static func cardHint(_ parts: [(gesture: GestureSetting.Gesture, action: String)]) -> String {
        parts.map { $0.gesture.title + t("：", ": ") + $0.action }.joined(separator: "   ")
    }
}
