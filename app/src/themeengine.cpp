#include "themeengine.h"

#include <QDir>
#include <QFile>
#include <QJsonDocument>
#include <QUrl>
#include <algorithm>

ThemeEngine::ThemeEngine(const QString& configDir, QObject* parent)
    : QObject(parent)
    , m_configPath(QDir(configDir).filePath("theme.json"))
{
    QDir().mkpath(configDir);
    load();
}

void ThemeEngine::setLayoutMode(const QString& v) {
    QString n = (v == "classic") ? "classic" : "revolver";
    if (m_layoutMode == n) return;
    m_layoutMode = n;
    emit changed();
}
void ThemeEngine::setRevolverCurve(double v) {
    v = std::clamp(v, 0.0, 140.0);
    if (qFuzzyCompare(m_revolverCurve, v)) return;
    m_revolverCurve = v;
    emit changed();
}
void ThemeEngine::setRevolverScaleTaper(double v) {
    v = std::clamp(v, 0.0, 0.35);
    if (qFuzzyCompare(m_revolverScaleTaper, v)) return;
    m_revolverScaleTaper = v;
    emit changed();
}
void ThemeEngine::setRevolverTilt(double v) {
    v = std::clamp(v, 0.0, 28.0);
    if (qFuzzyCompare(m_revolverTilt, v)) return;
    m_revolverTilt = v;
    emit changed();
}
void ThemeEngine::setRevolverCardHeight(double v) {
    v = std::clamp(v, 68.0, 150.0);
    if (qFuzzyCompare(m_revolverCardHeight, v)) return;
    m_revolverCardHeight = v;
    emit changed();
}
void ThemeEngine::setRevolverRadius(double v) {
    v = std::clamp(v, 10.0, 75.0);
    if (qFuzzyCompare(m_revolverRadius, v)) return;
    m_revolverRadius = v;
    emit changed();
}
void ThemeEngine::setRevolverSpacing(double v) {
    v = std::clamp(v, 2.0, 40.0);
    if (qFuzzyCompare(m_revolverSpacing, v)) return;
    m_revolverSpacing = v;
    emit changed();
}
void ThemeEngine::setSidebarWidth(double v) {
    v = (v <= 0.1) ? 0.0 : std::clamp(v, 220.0, 560.0);
    if (qFuzzyCompare(m_sidebarWidth, v)) return;
    m_sidebarWidth = v;
    emit changed();
}
void ThemeEngine::setSidebarSide(const QString& v) {
    QString n = (v == "right") ? "right" : "left";
    if (m_sidebarSide == n) return;
    m_sidebarSide = n;
    emit changed();
}
void ThemeEngine::setRevolverOffsetX(double v) {
    v = std::clamp(v, -64.0, 64.0);
    if (qFuzzyCompare(m_revolverOffsetX, v)) return;
    m_revolverOffsetX = v;
    emit changed();
}
void ThemeEngine::setWallpaperUrl(const QString& v) {
    QString n = normalizeLocalUrl(v);
    if (m_wallpaperUrl == n) return;
    m_wallpaperUrl = n;
    m_wallpaperKind = detectMediaKind(n);
    emit changed();
}
void ThemeEngine::setWallpaperKind(const QString& v) {
    if (m_wallpaperKind == v) return;
    m_wallpaperKind = v;
    emit changed();
}
void ThemeEngine::setWallpaperDim(double v) {
    v = std::clamp(v, 0.0, 0.9);
    if (qFuzzyCompare(m_wallpaperDim, v)) return;
    m_wallpaperDim = v;
    emit changed();
}
void ThemeEngine::setWallpaperBlur(double v) {
    v = std::clamp(v, 0.0, 64.0);
    if (qFuzzyCompare(m_wallpaperBlur, v)) return;
    m_wallpaperBlur = v;
    emit changed();
}
void ThemeEngine::setShaderStyle(const QString& v) {
    if (m_shaderStyle == v) return;
    m_shaderStyle = v;
    emit changed();
}
void ThemeEngine::setChatBackdropUrl(const QString& v) {
    QString n = normalizeLocalUrl(v);
    if (m_chatBackdropUrl == n) return;
    m_chatBackdropUrl = n;
    emit changed();
}
void ThemeEngine::setChatBackdropOpacity(double v) {
    v = std::clamp(v, 0.0, 1.0);
    if (qFuzzyCompare(m_chatBackdropOpacity, v)) return;
    m_chatBackdropOpacity = v;
    emit changed();
}
void ThemeEngine::setChatContainerRadius(double v) {
    v = std::clamp(v, 0.0, 64.0);
    if (qFuzzyCompare(m_chatContainerRadius, v)) return;
    m_chatContainerRadius = v;
    emit changed();
}
void ThemeEngine::setColorScheme(const QString& v) {
    QString n = (v == "light") ? "light" : "dark";
    if (m_colorScheme == n) return;
    m_colorScheme = n;
    if (n == "light") {
        m_panelColor = "#f4f6fb";
        m_panelBorderColor = "#ffffff";
        m_textPrimary = "#141418";
        m_textSecondary = "#4e515c";
        m_bubbleInColor = "#f5f6fa";
        m_bubbleTextInColor = "#141418";
        m_bubbleOutColor = "#181a22";
        m_bubbleTextOutColor = "#f5f6fa";
        if (m_wallpaperDim > 0.08) m_wallpaperDim = 0.04;
    } else {
        m_panelColor = "#181a20";
        m_panelBorderColor = "#ededed";
        m_textPrimary = "#ededed";
        m_textSecondary = "#a9aebc";
        m_bubbleInColor = "#181a22";
        m_bubbleTextInColor = "#ededed";
        m_bubbleOutColor = "#eef1f7";
        m_bubbleTextOutColor = "#14161d";
        if (m_wallpaperDim < 0.08) m_wallpaperDim = 0.14;
    }
    emit changed();
}
void ThemeEngine::toggleColorScheme() {
    setColorScheme(isLight() ? "dark" : "light");
    save();
}
void ThemeEngine::setGlobalBlurEnabled(bool v) {
    if (m_globalBlurEnabled == v) return;
    m_globalBlurEnabled = v;
    emit changed();
}
void ThemeEngine::setLiquidGlassEnabled(bool v) {
    if (m_liquidGlassEnabled == v) return;
    m_liquidGlassEnabled = v;
    emit changed();
}
void ThemeEngine::setGlassHighlight(double v) {
    v = std::clamp(v, 0.0, 1.0);
    if (qFuzzyCompare(m_glassHighlight, v)) return;
    m_glassHighlight = v;
    emit changed();
}
void ThemeEngine::setGlassRefraction(double v) {
    v = std::clamp(v, 0.0, 1.0);
    if (qFuzzyCompare(m_glassRefraction, v)) return;
    m_glassRefraction = v;
    emit changed();
}
void ThemeEngine::setControlRadius(double v) {
    v = std::clamp(v, 4.0, 32.0);
    if (qFuzzyCompare(m_controlRadius, v)) return;
    m_controlRadius = v;
    emit changed();
}
void ThemeEngine::setPanelColor(const QString& v) {
    if (m_panelColor == v) return;
    m_panelColor = v;
    emit changed();
}
void ThemeEngine::setPanelOpacity(double v) {
    v = std::clamp(v, 0.0, 1.0);
    if (qFuzzyCompare(m_panelOpacity, v)) return;
    m_panelOpacity = v;
    emit changed();
}
void ThemeEngine::setPanelBlur(double v) {
    v = std::clamp(v, 0.0, 64.0);
    if (qFuzzyCompare(m_panelBlur, v)) return;
    m_panelBlur = v;
    emit changed();
}
void ThemeEngine::setPanelBorderColor(const QString& v) {
    if (m_panelBorderColor == v) return;
    m_panelBorderColor = v;
    emit changed();
}
void ThemeEngine::setPanelBorderWidth(double v) {
    v = std::clamp(v, 0.0, 4.0);
    if (qFuzzyCompare(m_panelBorderWidth, v)) return;
    m_panelBorderWidth = v;
    emit changed();
}
void ThemeEngine::setPanelRadius(double v) {
    v = std::clamp(v, 0.0, 48.0);
    if (qFuzzyCompare(m_panelRadius, v)) return;
    m_panelRadius = v;
    emit changed();
}
void ThemeEngine::setAccentColor(const QString& v) {
    if (m_accentColor == v) return;
    m_accentColor = v;
    emit changed();
}
void ThemeEngine::setAccentSecondary(const QString& v) {
    if (m_accentSecondary == v) return;
    m_accentSecondary = v;
    emit changed();
}
void ThemeEngine::setTextPrimary(const QString& v) {
    if (m_textPrimary == v) return;
    m_textPrimary = v;
    emit changed();
}
void ThemeEngine::setTextSecondary(const QString& v) {
    if (m_textSecondary == v) return;
    m_textSecondary = v;
    emit changed();
}
void ThemeEngine::setBubbleInColor(const QString& v) {
    if (m_bubbleInColor == v) return;
    m_bubbleInColor = v;
    emit changed();
}
void ThemeEngine::setBubbleInOpacity(double v) {
    v = std::clamp(v, 0.0, 1.0);
    if (qFuzzyCompare(m_bubbleInOpacity, v)) return;
    m_bubbleInOpacity = v;
    emit changed();
}
void ThemeEngine::setBubbleOutColor(const QString& v) {
    if (m_bubbleOutColor == v) return;
    m_bubbleOutColor = v;
    emit changed();
}
void ThemeEngine::setBubbleOutOpacity(double v) {
    v = std::clamp(v, 0.0, 1.0);
    if (qFuzzyCompare(m_bubbleOutOpacity, v)) return;
    m_bubbleOutOpacity = v;
    emit changed();
}
void ThemeEngine::setBubbleTextInColor(const QString& v) {
    if (m_bubbleTextInColor == v) return;
    m_bubbleTextInColor = v;
    emit changed();
}
void ThemeEngine::setBubbleTextOutColor(const QString& v) {
    if (m_bubbleTextOutColor == v) return;
    m_bubbleTextOutColor = v;
    emit changed();
}
void ThemeEngine::setBubbleBorderColor(const QString& v) {
    if (m_bubbleBorderColor == v) return;
    m_bubbleBorderColor = v;
    emit changed();
}
void ThemeEngine::setBubbleBorderWidth(double v) {
    v = std::clamp(v, 0.0, 3.0);
    if (qFuzzyCompare(m_bubbleBorderWidth, v)) return;
    m_bubbleBorderWidth = v;
    emit changed();
}
void ThemeEngine::setBubbleRadius(double v) {
    v = std::clamp(v, 0.0, 32.0);
    if (qFuzzyCompare(m_bubbleRadius, v)) return;
    m_bubbleRadius = v;
    emit changed();
}
void ThemeEngine::setBubbleBlurEnabled(bool v) {
    if (m_bubbleBlurEnabled == v) return;
    m_bubbleBlurEnabled = v;
    emit changed();
}
void ThemeEngine::setReplyAccentColor(const QString& v) {
    if (m_replyAccentColor == v) return;
    m_replyAccentColor = v;
    emit changed();
}
void ThemeEngine::setFontFamily(const QString& v) {
    if (m_fontFamily == v) return;
    m_fontFamily = v;
    emit changed();
}
void ThemeEngine::setBaseFontSize(int v) {
    v = std::clamp(v, 10, 22);
    if (m_baseFontSize == v) return;
    m_baseFontSize = v;
    emit changed();
}
void ThemeEngine::setAppTitle(const QString& v) {
    if (m_appTitle == v) return;
    m_appTitle = v;
    emit changed();
}
void ThemeEngine::setAnimationsEnabled(bool v) {
    if (m_animationsEnabled == v) return;
    m_animationsEnabled = v;
    emit changed();
}
void ThemeEngine::setApplyFriendChatTheme(bool v) {
    if (m_applyFriendChatTheme == v) return;
    m_applyFriendChatTheme = v;
    emit changed();
}

// Profile custom setters
void ThemeEngine::setMyBannerUrl(const QString& v) {
    QString n = normalizeLocalUrl(v);
    if (m_myBannerUrl == n) return;
    m_myBannerUrl = n;
    QString kind = detectMediaKind(n);
    m_myBannerIsAnimated = (kind == "video" || kind == "animated");
    emit profileCustomChanged();
}
void ThemeEngine::setMyBannerIsAnimated(bool v) {
    if (m_myBannerIsAnimated == v) return;
    m_myBannerIsAnimated = v;
    emit profileCustomChanged();
}
void ThemeEngine::setMyProfileBgUrl(const QString& v) {
    QString n = normalizeLocalUrl(v);
    if (m_myProfileBgUrl == n) return;
    m_myProfileBgUrl = n;
    emit profileCustomChanged();
}
void ThemeEngine::setMyProfileBgColor(const QString& v) {
    if (m_myProfileBgColor == v) return;
    m_myProfileBgColor = v;
    emit profileCustomChanged();
}
void ThemeEngine::setMyProfileBgGradientEnd(const QString& v) {
    if (m_myProfileBgGradientEnd == v) return;
    m_myProfileBgGradientEnd = v;
    emit profileCustomChanged();
}
void ThemeEngine::setMyProfileBgOpacity(double v) {
    v = std::clamp(v, 0.0, 1.0);
    if (qFuzzyCompare(m_myProfileBgOpacity, v)) return;
    m_myProfileBgOpacity = v;
    emit profileCustomChanged();
}
void ThemeEngine::setMyProfileBgBlur(double v) {
    v = std::clamp(v, 0.0, 64.0);
    if (qFuzzyCompare(m_myProfileBgBlur, v)) return;
    m_myProfileBgBlur = v;
    emit profileCustomChanged();
}
void ThemeEngine::setMyNameColor(const QString& v) {
    if (m_myNameColor == v) return;
    m_myNameColor = v;
    emit profileCustomChanged();
}
void ThemeEngine::setMyStatusEmoji(const QString& v) {
    if (m_myStatusEmoji == v) return;
    m_myStatusEmoji = v;
    emit profileCustomChanged();
}
void ThemeEngine::setMyStatusImageUrl(const QString& v) {
    QString n = normalizeLocalUrl(v);
    if (m_myStatusImageUrl == n) return;
    m_myStatusImageUrl = n;
    emit profileCustomChanged();
}
void ThemeEngine::setMyAvatarFramePreset(const QString& v) {
    if (m_myAvatarFramePreset == v) return;
    m_myAvatarFramePreset = v;
    emit profileCustomChanged();
}
void ThemeEngine::setMyAvatarFrameUrl(const QString& v) {
    QString n = normalizeLocalUrl(v);
    if (m_myAvatarFrameUrl == n) return;
    m_myAvatarFrameUrl = n;
    emit profileCustomChanged();
}
void ThemeEngine::setMyAvatarRingColor(const QString& v) {
    if (m_myAvatarRingColor == v) return;
    m_myAvatarRingColor = v;
    emit profileCustomChanged();
}
void ThemeEngine::setMyAvatarRingStyle(const QString& v) {
    if (m_myAvatarRingStyle == v) return;
    m_myAvatarRingStyle = v;
    emit profileCustomChanged();
}
void ThemeEngine::setMyBioText(const QString& v) {
    if (m_myBioText == v) return;
    m_myBioText = v;
    emit profileCustomChanged();
}
void ThemeEngine::setMyBioFont(const QString& v) {
    if (m_myBioFont == v) return;
    m_myBioFont = v;
    emit profileCustomChanged();
}
void ThemeEngine::setMyBioColor(const QString& v) {
    if (m_myBioColor == v) return;
    m_myBioColor = v;
    emit profileCustomChanged();
}
void ThemeEngine::setMyTrackTitle(const QString& v) {
    if (m_myTrackTitle == v) return;
    m_myTrackTitle = v;
    emit profileCustomChanged();
}
void ThemeEngine::setMyTrackArtist(const QString& v) {
    if (m_myTrackArtist == v) return;
    m_myTrackArtist = v;
    emit profileCustomChanged();
}
void ThemeEngine::setMyTrackUrl(const QString& v) {
    if (m_myTrackUrl == v) return;
    m_myTrackUrl = v;
    emit profileCustomChanged();
}
void ThemeEngine::setMyCustomBadgeText(const QString& v) {
    if (m_myCustomBadgeText == v) return;
    m_myCustomBadgeText = v;
    emit profileCustomChanged();
}
void ThemeEngine::setMyCustomBadgeColor(const QString& v) {
    if (m_myCustomBadgeColor == v) return;
    m_myCustomBadgeColor = v;
    emit profileCustomChanged();
}
void ThemeEngine::setSyncServerUrl(const QString& v) {
    QString trimmed = v.trimmed();
    while (trimmed.endsWith('/')) trimmed.chop(1);
    if (m_syncServerUrl == trimmed) return;
    m_syncServerUrl = trimmed;
    emit syncConfigChanged();
}

void ThemeEngine::applyPreset(const QString& presetId) {
    m_previewingFriend = false;
    if (presetId == "sakura") {
        m_activePresetName = "Sakura Glass";
        m_layoutMode = "classic";
        m_wallpaperUrl = "qrc:/presets/sakura_bg.jpg";
        m_wallpaperKind = "image";
        m_wallpaperDim = 0.16;
        m_wallpaperBlur = 0.0;
        m_shaderStyle = "none";
        m_chatBackdropUrl = "";
        m_chatBackdropOpacity = 0.0;
        m_chatContainerRadius = 16.0;
        m_globalBlurEnabled = true;
        m_panelColor = "#141416";
        m_panelOpacity = 0.74;
        m_panelBlur = 24.0;
        m_panelBorderColor = "#ededed";
        m_panelBorderWidth = 1.0;
        m_panelRadius = 18.0;
        m_controlRadius = 18.0;
        m_colorScheme = "dark";
        m_liquidGlassEnabled = true;
        m_glassHighlight = 0.72;
        m_glassRefraction = 0.58;
        m_accentColor = "#e4a8c4";
        m_accentSecondary = "#a1a1a6";
        m_textPrimary = "#ededed";
        m_textSecondary = "#a1a1a6";
        m_bubbleInColor = "#141416";
        m_bubbleInOpacity = 0.54;
        m_bubbleOutColor = "#ededed";
        m_bubbleOutOpacity = 0.82;
        m_bubbleTextInColor = "#ededed";
        m_bubbleTextOutColor = "#141415";
        m_bubbleBorderColor = "#ededed";
        m_bubbleBorderWidth = 0.5;
        m_bubbleRadius = 16.0;
        m_bubbleBlurEnabled = false;
        m_replyAccentColor = "#e4a8c4";
    } else if (presetId == "liquid_light") {
        m_activePresetName = "Liquid Glass Light";
        m_colorScheme = "light";
        m_layoutMode = "revolver";
        m_revolverCurve = 52.0;
        m_revolverScaleTaper = 0.12;
        m_revolverTilt = 7.0;
        m_revolverCardHeight = 92.0;
        m_revolverRadius = 46.0;
        m_revolverSpacing = 10.0;
        m_wallpaperUrl = "qrc:/presets/sakura_bg.jpg";
        m_wallpaperKind = "image";
        m_wallpaperDim = 0.0;
        m_wallpaperBlur = 10.0;
        m_shaderStyle = "none";
        m_chatBackdropUrl = "";
        m_chatBackdropOpacity = 0.0;
        m_chatContainerRadius = 30.0;
        m_globalBlurEnabled = true;
        m_liquidGlassEnabled = true;
        m_glassHighlight = 0.92;
        m_glassRefraction = 0.82;
        m_panelColor = "#f6f8fc";
        m_panelOpacity = 0.36;
        m_panelBlur = 32.0;
        m_panelBorderColor = "#ffffff";
        m_panelBorderWidth = 1.0;
        m_panelRadius = 26.0;
        m_controlRadius = 24.0;
        m_accentColor = "#2a6ef4";
        m_accentSecondary = "#6b7280";
        m_textPrimary = "#141418";
        m_textSecondary = "#424652";
        m_bubbleInColor = "#ffffff";
        m_bubbleInOpacity = 0.56;
        m_bubbleOutColor = "#14161e";
        m_bubbleOutOpacity = 0.86;
        m_bubbleTextInColor = "#141418";
        m_bubbleTextOutColor = "#f7f8fc";
        m_bubbleBorderColor = "#ffffff";
        m_bubbleBorderWidth = 0.8;
        m_bubbleRadius = 20.0;
        m_bubbleBlurEnabled = false;
        m_replyAccentColor = "#2a6ef4";
    } else if (presetId == "liquid_dark") {
        m_activePresetName = "Liquid Glass Dark";
        m_colorScheme = "dark";
        m_layoutMode = "revolver";
        m_revolverCurve = 54.0;
        m_revolverScaleTaper = 0.13;
        m_revolverTilt = 8.0;
        m_revolverCardHeight = 92.0;
        m_revolverRadius = 46.0;
        m_revolverSpacing = 10.0;
        m_wallpaperUrl = "qrc:/presets/rei_bg.jpg";
        m_wallpaperKind = "image";
        m_wallpaperDim = 0.10;
        m_wallpaperBlur = 8.0;
        m_shaderStyle = "none";
        m_chatBackdropUrl = "qrc:/presets/chat_glass_art.jpg";
        m_chatBackdropOpacity = 0.42;
        m_chatContainerRadius = 30.0;
        m_globalBlurEnabled = true;
        m_liquidGlassEnabled = true;
        m_glassHighlight = 0.90;
        m_glassRefraction = 0.80;
        m_panelColor = "#181a24";
        m_panelOpacity = 0.34;
        m_panelBlur = 32.0;
        m_panelBorderColor = "#ffffff";
        m_panelBorderWidth = 1.0;
        m_panelRadius = 26.0;
        m_controlRadius = 24.0;
        m_accentColor = "#9db4dc";
        m_accentSecondary = "#a1a1a6";
        m_textPrimary = "#f4f6fb";
        m_textSecondary = "#c2c9d6";
        m_bubbleInColor = "#181b26";
        m_bubbleInOpacity = 0.48;
        m_bubbleOutColor = "#f2f5fb";
        m_bubbleOutOpacity = 0.86;
        m_bubbleTextInColor = "#f4f6fb";
        m_bubbleTextOutColor = "#14161d";
        m_bubbleBorderColor = "#ffffff";
        m_bubbleBorderWidth = 0.8;
        m_bubbleRadius = 20.0;
        m_bubbleBlurEnabled = false;
        m_replyAccentColor = "#9db4dc";
    } else if (presetId == "snow") {
        m_activePresetName = "Snow Light";
        m_colorScheme = "light";
        m_layoutMode = "classic";
        m_wallpaperUrl = "";
        m_wallpaperKind = "shader";
        m_wallpaperDim = 0.0;
        m_wallpaperBlur = 0.0;
        m_shaderStyle = "none";
        m_chatBackdropUrl = "";
        m_chatBackdropOpacity = 0.0;
        m_chatContainerRadius = 18.0;
        m_globalBlurEnabled = false;
        m_liquidGlassEnabled = false;
        m_panelColor = "#f4f5f8";
        m_panelOpacity = 0.96;
        m_panelBlur = 12.0;
        m_panelBorderColor = "#141418";
        m_panelBorderWidth = 1.0;
        m_panelRadius = 16.0;
        m_controlRadius = 10.0;
        m_accentColor = "#2a6ef4";
        m_accentSecondary = "#6b7280";
        m_textPrimary = "#141418";
        m_textSecondary = "#5a5e6b";
        m_bubbleInColor = "#e7e9f0";
        m_bubbleInOpacity = 1.0;
        m_bubbleOutColor = "#141418";
        m_bubbleOutOpacity = 1.0;
        m_bubbleTextInColor = "#141418";
        m_bubbleTextOutColor = "#f7f8fb";
        m_bubbleBorderColor = "#141418";
        m_bubbleBorderWidth = 0.0;
        m_bubbleRadius = 14.0;
        m_bubbleBlurEnabled = false;
        m_replyAccentColor = "#2a6ef4";
    } else if (presetId == "transparent") {
        m_activePresetName = "Прозрачные баблы";
        m_colorScheme = "dark";
        m_layoutMode = "classic";
        m_wallpaperUrl = "qrc:/presets/sakura_bg.jpg";
        m_wallpaperKind = "image";
        m_wallpaperDim = 0.34;
        m_wallpaperBlur = 0.0;
        m_shaderStyle = "none";
        m_chatBackdropUrl = "";
        m_chatBackdropOpacity = 0.0;
        m_liquidGlassEnabled = true;
        m_glassHighlight = 0.68;
        m_glassRefraction = 0.50;
        m_panelColor = "#141416";
        m_panelOpacity = 0.52;
        m_panelBlur = 28.0;
        m_panelBorderColor = "#ededed";
        m_panelBorderWidth = 1.0;
        m_panelRadius = 18.0;
        m_controlRadius = 18.0;
        m_accentColor = "#ededed";
        m_accentSecondary = "#a1a1a6";
        m_textPrimary = "#ededed";
        m_textSecondary = "#b5b5ba";
        m_bubbleInColor = "#000000";
        m_bubbleInOpacity = 0.0;
        m_bubbleOutColor = "#ffffff";
        m_bubbleOutOpacity = 0.0;
        m_bubbleTextInColor = "#ffffff";
        m_bubbleTextOutColor = "#ffffff";
        m_bubbleBorderColor = "#ededed";
        m_bubbleBorderWidth = 0.5;
        m_bubbleRadius = 16.0;
        m_bubbleBlurEnabled = false;
        m_replyAccentColor = "#ededed";
    } else if (presetId == "obsidian") {
        m_activePresetName = "Obsidian Aurora";
        m_colorScheme = "dark";
        m_layoutMode = "revolver";
        m_revolverCurve = 56.0;
        m_revolverScaleTaper = 0.14;
        m_revolverTilt = 10.0;
        m_wallpaperUrl = "";
        m_wallpaperKind = "shader";
        m_wallpaperDim = 0.20;
        m_wallpaperBlur = 0.0;
        m_shaderStyle = "aurora";
        m_chatBackdropUrl = "";
        m_chatBackdropOpacity = 0.0;
        m_chatContainerRadius = 20.0;
        m_globalBlurEnabled = true;
        m_liquidGlassEnabled = false;
        m_panelColor = "#141416";
        m_panelOpacity = 0.72;
        m_panelBlur = 28.0;
        m_panelBorderColor = "#ededed";
        m_panelBorderWidth = 1.0;
        m_panelRadius = 16.0;
        m_controlRadius = 8.0;
        m_accentColor = "#ededed";
        m_accentSecondary = "#4cc38a";
        m_textPrimary = "#ededed";
        m_textSecondary = "#a1a1a6";
        m_bubbleInColor = "#19191b";
        m_bubbleInOpacity = 0.68;
        m_bubbleOutColor = "#ededed";
        m_bubbleOutOpacity = 0.88;
        m_bubbleTextInColor = "#ededed";
        m_bubbleTextOutColor = "#141415";
        m_bubbleBorderColor = "#ededed";
        m_bubbleBorderWidth = 0.5;
        m_bubbleRadius = 12.0;
        m_bubbleBlurEnabled = false;
        m_replyAccentColor = "#a1a1a6";
    } else if (presetId == "cyber") {
        m_activePresetName = "Cyber Grid";
        m_colorScheme = "dark";
        m_layoutMode = "revolver";
        m_revolverCurve = 64.0;
        m_revolverScaleTaper = 0.16;
        m_revolverTilt = 12.0;
        m_wallpaperUrl = "";
        m_wallpaperKind = "shader";
        m_wallpaperDim = 0.22;
        m_wallpaperBlur = 0.0;
        m_shaderStyle = "cyber";
        m_chatBackdropUrl = "";
        m_chatBackdropOpacity = 0.0;
        m_chatContainerRadius = 16.0;
        m_globalBlurEnabled = true;
        m_liquidGlassEnabled = false;
        m_panelColor = "#141416";
        m_panelOpacity = 0.70;
        m_panelBlur = 20.0;
        m_panelBorderColor = "#ededed";
        m_panelBorderWidth = 1.0;
        m_panelRadius = 16.0;
        m_controlRadius = 8.0;
        m_accentColor = "#4cc38a";
        m_accentSecondary = "#a1a1a6";
        m_textPrimary = "#ededed";
        m_textSecondary = "#a1a1a6";
        m_bubbleInColor = "#19191b";
        m_bubbleInOpacity = 0.64;
        m_bubbleOutColor = "#232325";
        m_bubbleOutOpacity = 0.82;
        m_bubbleTextInColor = "#ededed";
        m_bubbleTextOutColor = "#ededed";
        m_bubbleBorderColor = "#ededed";
        m_bubbleBorderWidth = 0.5;
        m_bubbleRadius = 12.0;
        m_bubbleBlurEnabled = false;
        m_replyAccentColor = "#4cc38a";
    } else {
        // Default: "rei" (calm slate-blue Liquid Glass matching Reference 1)
        m_activePresetName = "Rei Glass";
        m_colorScheme = "dark";
        m_layoutMode = "revolver";
        m_revolverCurve = 52.0;
        m_revolverScaleTaper = 0.14;
        m_revolverTilt = 8.0;
        m_revolverCardHeight = 96.0;
        m_revolverRadius = 48.0;
        m_revolverSpacing = 12.0;
        m_wallpaperUrl = "qrc:/presets/rei_bg.jpg";
        m_wallpaperKind = "image";
        m_wallpaperDim = 0.12;
        m_wallpaperBlur = 0.0;
        m_shaderStyle = "none";
        m_chatBackdropUrl = "qrc:/presets/chat_glass_art.jpg";
        m_chatBackdropOpacity = 0.72;
        m_chatContainerRadius = 28.0;
        m_globalBlurEnabled = true;
        m_liquidGlassEnabled = true;
        m_glassHighlight = 0.78;
        m_glassRefraction = 0.68;
        m_panelColor = "#1c1f26";
        m_panelOpacity = 0.44;
        m_panelBlur = 24.0;
        m_panelBorderColor = "#ededed";
        m_panelBorderWidth = 1.0;
        m_panelRadius = 22.0;
        m_controlRadius = 18.0;
        m_accentColor = "#9db4dc";
        m_accentSecondary = "#a1a1a6";
        m_textPrimary = "#ededed";
        m_textSecondary = "#c2c9d6";
        m_bubbleInColor = "#191c24";
        m_bubbleInOpacity = 0.56;
        m_bubbleOutColor = "#eef1f7";
        m_bubbleOutOpacity = 0.84;
        m_bubbleTextInColor = "#ededed";
        m_bubbleTextOutColor = "#14161d";
        m_bubbleBorderColor = "#ededed";
        m_bubbleBorderWidth = 0.5;
        m_bubbleRadius = 18.0;
        m_bubbleBlurEnabled = false;
        m_replyAccentColor = "#9db4dc";
    }
    emit changed();
    save();
}

QJsonObject ThemeEngine::themeToJson() const {
    return {
        {"activePresetName", m_activePresetName},
        {"colorScheme", m_colorScheme},
        {"layoutMode", m_layoutMode},
        {"revolverCurve", m_revolverCurve},
        {"revolverScaleTaper", m_revolverScaleTaper},
        {"revolverTilt", m_revolverTilt},
        {"revolverCardHeight", m_revolverCardHeight},
        {"revolverRadius", m_revolverRadius},
        {"revolverSpacing", m_revolverSpacing},
        {"sidebarWidth", m_sidebarWidth},
        {"sidebarSide", m_sidebarSide},
        {"revolverOffsetX", m_revolverOffsetX},
        {"wallpaperUrl", m_wallpaperUrl},
        {"wallpaperKind", m_wallpaperKind},
        {"wallpaperDim", m_wallpaperDim},
        {"wallpaperBlur", m_wallpaperBlur},
        {"shaderStyle", m_shaderStyle},
        {"chatBackdropUrl", m_chatBackdropUrl},
        {"chatBackdropOpacity", m_chatBackdropOpacity},
        {"chatContainerRadius", m_chatContainerRadius},
        {"globalBlurEnabled", m_globalBlurEnabled},
        {"liquidGlassEnabled", m_liquidGlassEnabled},
        {"glassHighlight", m_glassHighlight},
        {"glassRefraction", m_glassRefraction},
        {"controlRadius", m_controlRadius},
        {"panelColor", m_panelColor},
        {"panelOpacity", m_panelOpacity},
        {"panelBlur", m_panelBlur},
        {"panelBorderColor", m_panelBorderColor},
        {"panelBorderWidth", m_panelBorderWidth},
        {"panelRadius", m_panelRadius},
        {"accentColor", m_accentColor},
        {"accentSecondary", m_accentSecondary},
        {"textPrimary", m_textPrimary},
        {"textSecondary", m_textSecondary},
        {"bubbleInColor", m_bubbleInColor},
        {"bubbleInOpacity", m_bubbleInOpacity},
        {"bubbleOutColor", m_bubbleOutColor},
        {"bubbleOutOpacity", m_bubbleOutOpacity},
        {"bubbleTextInColor", m_bubbleTextInColor},
        {"bubbleTextOutColor", m_bubbleTextOutColor},
        {"bubbleBorderColor", m_bubbleBorderColor},
        {"bubbleBorderWidth", m_bubbleBorderWidth},
        {"bubbleRadius", m_bubbleRadius},
        {"bubbleBlurEnabled", m_bubbleBlurEnabled},
        {"replyAccentColor", m_replyAccentColor},
        {"fontFamily", m_fontFamily},
        {"baseFontSize", m_baseFontSize},
        {"appTitle", m_appTitle},
        {"animationsEnabled", m_animationsEnabled},
        {"applyFriendChatTheme", m_applyFriendChatTheme},
        // Synced profile fields
        {"myBannerUrl", m_myBannerUrl},
        {"myBannerIsAnimated", m_myBannerIsAnimated},
        {"myProfileBgUrl", m_myProfileBgUrl},
        {"myProfileBgColor", m_myProfileBgColor},
        {"myProfileBgGradientEnd", m_myProfileBgGradientEnd},
        {"myProfileBgOpacity", m_myProfileBgOpacity},
        {"myProfileBgBlur", m_myProfileBgBlur},
        {"myNameColor", m_myNameColor},
        {"myStatusEmoji", m_myStatusEmoji},
        {"myStatusImageUrl", m_myStatusImageUrl},
        {"myAvatarFramePreset", m_myAvatarFramePreset},
        {"myAvatarFrameUrl", m_myAvatarFrameUrl},
        {"myAvatarRingColor", m_myAvatarRingColor},
        {"myAvatarRingStyle", m_myAvatarRingStyle},
        {"myBioText", m_myBioText},
        {"myBioFont", m_myBioFont},
        {"myBioColor", m_myBioColor},
        {"myTrackTitle", m_myTrackTitle},
        {"myTrackArtist", m_myTrackArtist},
        {"myTrackUrl", m_myTrackUrl},
        {"myCustomBadgeText", m_myCustomBadgeText},
        {"myCustomBadgeColor", m_myCustomBadgeColor},
        {"syncServerUrl", m_syncServerUrl},
    };
}

void ThemeEngine::applyThemeJson(const QJsonObject& o, bool includeProfile, bool persist) {
    auto str = [&](const char* k, QString& dst) {
        if (o.contains(k) && o[k].isString()) dst = o[k].toString();
    };
    auto dbl = [&](const char* k, double& dst) {
        if (o.contains(k) && o[k].isDouble()) dst = o[k].toDouble();
    };
    auto bl = [&](const char* k, bool& dst) {
        if (o.contains(k) && o[k].isBool()) dst = o[k].toBool();
    };

    str("activePresetName", m_activePresetName);
    str("colorScheme", m_colorScheme);
    if (m_colorScheme != "light") m_colorScheme = "dark";
    str("layoutMode", m_layoutMode);
    dbl("revolverCurve", m_revolverCurve);
    dbl("revolverScaleTaper", m_revolverScaleTaper);
    dbl("revolverTilt", m_revolverTilt);
    dbl("revolverCardHeight", m_revolverCardHeight);
    dbl("revolverRadius", m_revolverRadius);
    dbl("revolverSpacing", m_revolverSpacing);
    dbl("sidebarWidth", m_sidebarWidth);
    str("sidebarSide", m_sidebarSide);
    dbl("revolverOffsetX", m_revolverOffsetX);
    str("wallpaperUrl", m_wallpaperUrl);
    str("wallpaperKind", m_wallpaperKind);
    dbl("wallpaperDim", m_wallpaperDim);
    dbl("wallpaperBlur", m_wallpaperBlur);
    str("shaderStyle", m_shaderStyle);
    str("chatBackdropUrl", m_chatBackdropUrl);
    dbl("chatBackdropOpacity", m_chatBackdropOpacity);
    dbl("chatContainerRadius", m_chatContainerRadius);
    bl("globalBlurEnabled", m_globalBlurEnabled);
    bl("liquidGlassEnabled", m_liquidGlassEnabled);
    dbl("glassHighlight", m_glassHighlight);
    dbl("glassRefraction", m_glassRefraction);
    dbl("controlRadius", m_controlRadius);
    str("panelColor", m_panelColor);
    dbl("panelOpacity", m_panelOpacity);
    dbl("panelBlur", m_panelBlur);
    str("panelBorderColor", m_panelBorderColor);
    dbl("panelBorderWidth", m_panelBorderWidth);
    dbl("panelRadius", m_panelRadius);
    str("accentColor", m_accentColor);
    str("accentSecondary", m_accentSecondary);
    str("textPrimary", m_textPrimary);
    str("textSecondary", m_textSecondary);
    str("bubbleInColor", m_bubbleInColor);
    dbl("bubbleInOpacity", m_bubbleInOpacity);
    str("bubbleOutColor", m_bubbleOutColor);
    dbl("bubbleOutOpacity", m_bubbleOutOpacity);
    str("bubbleTextInColor", m_bubbleTextInColor);
    str("bubbleTextOutColor", m_bubbleTextOutColor);
    str("bubbleBorderColor", m_bubbleBorderColor);
    dbl("bubbleBorderWidth", m_bubbleBorderWidth);
    dbl("bubbleRadius", m_bubbleRadius);
    bl("bubbleBlurEnabled", m_bubbleBlurEnabled);
    str("replyAccentColor", m_replyAccentColor);
    str("fontFamily", m_fontFamily);
    if (o.contains("baseFontSize") && o["baseFontSize"].isDouble())
        m_baseFontSize = std::clamp(o["baseFontSize"].toInt(), 10, 22);
    str("appTitle", m_appTitle);
    bl("animationsEnabled", m_animationsEnabled);
    bl("applyFriendChatTheme", m_applyFriendChatTheme);

    if (includeProfile) {
        str("myBannerUrl", m_myBannerUrl);
        bl("myBannerIsAnimated", m_myBannerIsAnimated);
        str("myProfileBgUrl", m_myProfileBgUrl);
        str("myProfileBgColor", m_myProfileBgColor);
        str("myProfileBgGradientEnd", m_myProfileBgGradientEnd);
        dbl("myProfileBgOpacity", m_myProfileBgOpacity);
        dbl("myProfileBgBlur", m_myProfileBgBlur);
        str("myNameColor", m_myNameColor);
        str("myStatusEmoji", m_myStatusEmoji);
        str("myStatusImageUrl", m_myStatusImageUrl);
        str("myAvatarFramePreset", m_myAvatarFramePreset);
        str("myAvatarFrameUrl", m_myAvatarFrameUrl);
        str("myAvatarRingColor", m_myAvatarRingColor);
        str("myAvatarRingStyle", m_myAvatarRingStyle);
        str("myBioText", m_myBioText);
        str("myBioFont", m_myBioFont);
        str("myBioColor", m_myBioColor);
        str("myTrackTitle", m_myTrackTitle);
        str("myTrackArtist", m_myTrackArtist);
        str("myTrackUrl", m_myTrackUrl);
        str("myCustomBadgeText", m_myCustomBadgeText);
        str("myCustomBadgeColor", m_myCustomBadgeColor);
        str("syncServerUrl", m_syncServerUrl);
        emit profileCustomChanged();
        emit syncConfigChanged();
    }

    emit changed();
    if (persist) save();
}

QString ThemeEngine::exportThemeJson() const {
    return QString::fromUtf8(QJsonDocument(themeToJson()).toJson(QJsonDocument::Indented));
}

bool ThemeEngine::importThemeJson(const QString& json) {
    QJsonParseError err{};
    auto doc = QJsonDocument::fromJson(json.toUtf8(), &err);
    if (err.error != QJsonParseError::NoError || !doc.isObject()) return false;
    m_previewingFriend = false;
    applyThemeJson(doc.object(), true, true);
    return true;
}

bool ThemeEngine::exportThemeToFile(const QString& pathOrUrl) const {
    QUrl u(pathOrUrl);
    QString path = u.isLocalFile() ? u.toLocalFile() : pathOrUrl;
    QFile f(path);
    if (!f.open(QIODevice::WriteOnly | QIODevice::Truncate)) return false;
    f.write(exportThemeJson().toUtf8());
    return true;
}

bool ThemeEngine::importThemeFromFile(const QString& pathOrUrl) {
    QUrl u(pathOrUrl);
    QString path = u.isLocalFile() ? u.toLocalFile() : pathOrUrl;
    QFile f(path);
    if (!f.open(QIODevice::ReadOnly)) return false;
    return importThemeJson(QString::fromUtf8(f.readAll()));
}

void ThemeEngine::applyFriendThemeTemporary(const QVariantMap& themeMap) {
    if (themeMap.isEmpty()) return;
    if (!m_previewingFriend) {
        m_stashedOwnTheme = themeToJson();
        m_previewingFriend = true;
    }
    applyThemeJson(QJsonObject::fromVariantMap(themeMap), false, false);
}

void ThemeEngine::restoreOwnTheme() {
    if (!m_previewingFriend) return;
    m_previewingFriend = false;
    applyThemeJson(m_stashedOwnTheme, false, false);
}

void ThemeEngine::save() {
    QFile f(m_configPath);
    if (!f.open(QIODevice::WriteOnly | QIODevice::Truncate)) return;
    QJsonObject obj = m_previewingFriend ? m_stashedOwnTheme : themeToJson();
    f.write(QJsonDocument(obj).toJson(QJsonDocument::Indented));
}

void ThemeEngine::load() {
    QFile f(m_configPath);
    if (!f.exists() || !f.open(QIODevice::ReadOnly)) return;
    QJsonParseError err{};
    auto doc = QJsonDocument::fromJson(f.readAll(), &err);
    if (err.error == QJsonParseError::NoError && doc.isObject()) {
        applyThemeJson(doc.object(), true, false);
    }
}

QVariantMap ThemeEngine::myProfileCustomizationMap(qint64 tgUserId, const QString& username, const QString& displayName) const {
    QJsonObject chatTheme = m_previewingFriend ? m_stashedOwnTheme : themeToJson();
    // Strip local server url / personal fields from embedded shared chat theme
    chatTheme.remove("syncServerUrl");
    chatTheme.remove("applyFriendChatTheme");

    return {
        {"tg_user_id", tgUserId},
        {"username", username},
        {"display_name", displayName},
        {"banner_url", m_myBannerUrl},
        {"banner_is_animated", m_myBannerIsAnimated},
        {"profile_bg_url", m_myProfileBgUrl},
        {"profile_bg_color", m_myProfileBgColor},
        {"profile_bg_gradient_end", m_myProfileBgGradientEnd},
        {"profile_bg_opacity", m_myProfileBgOpacity},
        {"profile_bg_blur", m_myProfileBgBlur},
        {"name_color", m_myNameColor},
        {"status_emoji", m_myStatusEmoji},
        {"status_image_url", m_myStatusImageUrl},
        {"avatar_frame_preset", m_myAvatarFramePreset},
        {"avatar_frame_url", m_myAvatarFrameUrl},
        {"avatar_ring_color", m_myAvatarRingColor},
        {"avatar_ring_style", m_myAvatarRingStyle},
        {"bio_text", m_myBioText},
        {"bio_font", m_myBioFont},
        {"bio_color", m_myBioColor},
        {"track_title", m_myTrackTitle},
        {"track_artist", m_myTrackArtist},
        {"track_url", m_myTrackUrl},
        {"custom_badge_text", m_myCustomBadgeText},
        {"custom_badge_color", m_myCustomBadgeColor},
        {"theme_json", chatTheme.toVariantMap()},
    };
}

QColor ThemeEngine::colorWithAlpha(const QString& hexColor, double alpha) const {
    QColor c(hexColor);
    if (!c.isValid()) c = QColor("#1e2433");
    c.setAlphaF(static_cast<float>(std::clamp(alpha, 0.0, 1.0)));
    return c;
}

QString ThemeEngine::detectMediaKind(const QString& url) const {
    QString lower = url.toLower();
    if (lower.isEmpty()) return (m_shaderStyle != "none") ? "shader" : "none";
    if (lower.endsWith(".mp4") || lower.endsWith(".webm") || lower.endsWith(".mkv") || lower.endsWith(".mov"))
        return "video";
    if (lower.endsWith(".gif") || lower.endsWith(".apng"))
        return "animated";
    return "image";
}

QString ThemeEngine::normalizeLocalUrl(const QString& pathOrUrl) const {
    QString trimmed = pathOrUrl.trimmed();
    if (trimmed.isEmpty()) return "";
    if (trimmed.startsWith("qrc:/") || trimmed.startsWith("http://") ||
        trimmed.startsWith("https://") || trimmed.startsWith("file://")) {
        return trimmed;
    }
    return QUrl::fromLocalFile(trimmed).toString();
}
