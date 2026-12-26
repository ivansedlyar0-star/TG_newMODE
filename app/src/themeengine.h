#pragma once

#include <QObject>
#include <QString>
#include <QVariantMap>
#include <QJsonObject>
#include <QColor>

class ThemeEngine : public QObject {
    Q_OBJECT

    // Layout
    Q_PROPERTY(QString layoutMode READ layoutMode WRITE setLayoutMode NOTIFY changed)
    Q_PROPERTY(double revolverCurve READ revolverCurve WRITE setRevolverCurve NOTIFY changed)
    Q_PROPERTY(double revolverScaleTaper READ revolverScaleTaper WRITE setRevolverScaleTaper NOTIFY changed)
    Q_PROPERTY(double revolverTilt READ revolverTilt WRITE setRevolverTilt NOTIFY changed)
    Q_PROPERTY(double revolverCardHeight READ revolverCardHeight WRITE setRevolverCardHeight NOTIFY changed)
    Q_PROPERTY(double revolverRadius READ revolverRadius WRITE setRevolverRadius NOTIFY changed)
    Q_PROPERTY(double revolverSpacing READ revolverSpacing WRITE setRevolverSpacing NOTIFY changed)
    Q_PROPERTY(double sidebarWidth READ sidebarWidth WRITE setSidebarWidth NOTIFY changed)
    Q_PROPERTY(QString sidebarSide READ sidebarSide WRITE setSidebarSide NOTIFY changed)
    Q_PROPERTY(double revolverOffsetX READ revolverOffsetX WRITE setRevolverOffsetX NOTIFY changed)

    // Global wallpaper (static / animated GIF / MP4 / WebM / GPU shader)
    Q_PROPERTY(QString wallpaperUrl READ wallpaperUrl WRITE setWallpaperUrl NOTIFY changed)
    Q_PROPERTY(QString wallpaperKind READ wallpaperKind WRITE setWallpaperKind NOTIFY changed)
    Q_PROPERTY(double wallpaperDim READ wallpaperDim WRITE setWallpaperDim NOTIFY changed)
    Q_PROPERTY(double wallpaperBlur READ wallpaperBlur WRITE setWallpaperBlur NOTIFY changed)
    Q_PROPERTY(QString shaderStyle READ shaderStyle WRITE setShaderStyle NOTIFY changed)

    // Chat panel backdrop (like Rei portrait inside rounded glass container)
    Q_PROPERTY(QString chatBackdropUrl READ chatBackdropUrl WRITE setChatBackdropUrl NOTIFY changed)
    Q_PROPERTY(double chatBackdropOpacity READ chatBackdropOpacity WRITE setChatBackdropOpacity NOTIFY changed)
    Q_PROPERTY(double chatContainerRadius READ chatContainerRadius WRITE setChatContainerRadius NOTIFY changed)

    // Glass panels & iOS Liquid Glass
    Q_PROPERTY(QString colorScheme READ colorScheme WRITE setColorScheme NOTIFY changed)
    Q_PROPERTY(bool isLight READ isLight NOTIFY changed)
    Q_PROPERTY(bool globalBlurEnabled READ globalBlurEnabled WRITE setGlobalBlurEnabled NOTIFY changed)
    Q_PROPERTY(bool liquidGlassEnabled READ liquidGlassEnabled WRITE setLiquidGlassEnabled NOTIFY changed)
    Q_PROPERTY(double glassHighlight READ glassHighlight WRITE setGlassHighlight NOTIFY changed)
    Q_PROPERTY(double glassRefraction READ glassRefraction WRITE setGlassRefraction NOTIFY changed)
    Q_PROPERTY(double controlRadius READ controlRadius WRITE setControlRadius NOTIFY changed)
    Q_PROPERTY(QString panelColor READ panelColor WRITE setPanelColor NOTIFY changed)
    Q_PROPERTY(double panelOpacity READ panelOpacity WRITE setPanelOpacity NOTIFY changed)
    Q_PROPERTY(double panelBlur READ panelBlur WRITE setPanelBlur NOTIFY changed)
    Q_PROPERTY(QString panelBorderColor READ panelBorderColor WRITE setPanelBorderColor NOTIFY changed)
    Q_PROPERTY(double panelBorderWidth READ panelBorderWidth WRITE setPanelBorderWidth NOTIFY changed)
    Q_PROPERTY(double panelRadius READ panelRadius WRITE setPanelRadius NOTIFY changed)
    Q_PROPERTY(QString accentColor READ accentColor WRITE setAccentColor NOTIFY changed)
    Q_PROPERTY(QString accentSecondary READ accentSecondary WRITE setAccentSecondary NOTIFY changed)
    Q_PROPERTY(QString textPrimary READ textPrimary WRITE setTextPrimary NOTIFY changed)
    Q_PROPERTY(QString textSecondary READ textSecondary WRITE setTextSecondary NOTIFY changed)

    // Derived semantic UI tokens (adapt automatically to dark/light)
    Q_PROPERTY(QString uiSurface READ uiSurface NOTIFY changed)
    Q_PROPERTY(QString uiSurfaceAlt READ uiSurfaceAlt NOTIFY changed)
    Q_PROPERTY(QString uiBorder READ uiBorder NOTIFY changed)
    Q_PROPERTY(QString uiText READ uiText NOTIFY changed)
    Q_PROPERTY(QString uiTextMuted READ uiTextMuted NOTIFY changed)
    Q_PROPERTY(QString uiAccentBtnBg READ uiAccentBtnBg NOTIFY changed)
    Q_PROPERTY(QString uiAccentBtnFg READ uiAccentBtnFg NOTIFY changed)

    // Message bubbles (0.0 = completely transparent!)
    Q_PROPERTY(QString bubbleInColor READ bubbleInColor WRITE setBubbleInColor NOTIFY changed)
    Q_PROPERTY(double bubbleInOpacity READ bubbleInOpacity WRITE setBubbleInOpacity NOTIFY changed)
    Q_PROPERTY(QString bubbleOutColor READ bubbleOutColor WRITE setBubbleOutColor NOTIFY changed)
    Q_PROPERTY(double bubbleOutOpacity READ bubbleOutOpacity WRITE setBubbleOutOpacity NOTIFY changed)
    Q_PROPERTY(QString bubbleTextInColor READ bubbleTextInColor WRITE setBubbleTextInColor NOTIFY changed)
    Q_PROPERTY(QString bubbleTextOutColor READ bubbleTextOutColor WRITE setBubbleTextOutColor NOTIFY changed)
    Q_PROPERTY(QString bubbleBorderColor READ bubbleBorderColor WRITE setBubbleBorderColor NOTIFY changed)
    Q_PROPERTY(double bubbleBorderWidth READ bubbleBorderWidth WRITE setBubbleBorderWidth NOTIFY changed)
    Q_PROPERTY(double bubbleRadius READ bubbleRadius WRITE setBubbleRadius NOTIFY changed)
    Q_PROPERTY(bool bubbleBlurEnabled READ bubbleBlurEnabled WRITE setBubbleBlurEnabled NOTIFY changed)
    Q_PROPERTY(QString replyAccentColor READ replyAccentColor WRITE setReplyAccentColor NOTIFY changed)

    // Typography & performance
    Q_PROPERTY(QString fontFamily READ fontFamily WRITE setFontFamily NOTIFY changed)
    Q_PROPERTY(int baseFontSize READ baseFontSize WRITE setBaseFontSize NOTIFY changed)
    Q_PROPERTY(QString appTitle READ appTitle WRITE setAppTitle NOTIFY changed)
    Q_PROPERTY(bool animationsEnabled READ animationsEnabled WRITE setAnimationsEnabled NOTIFY changed)
    Q_PROPERTY(bool applyFriendChatTheme READ applyFriendChatTheme WRITE setApplyFriendChatTheme NOTIFY changed)
    Q_PROPERTY(bool previewingFriendTheme READ previewingFriendTheme NOTIFY changed)
    Q_PROPERTY(QString activePresetName READ activePresetName NOTIFY changed)

    // My synced profile customization (seen by ALL other mod users!)
    Q_PROPERTY(QString myBannerUrl READ myBannerUrl WRITE setMyBannerUrl NOTIFY profileCustomChanged)
    Q_PROPERTY(bool myBannerIsAnimated READ myBannerIsAnimated WRITE setMyBannerIsAnimated NOTIFY profileCustomChanged)
    Q_PROPERTY(QString myProfileBgUrl READ myProfileBgUrl WRITE setMyProfileBgUrl NOTIFY profileCustomChanged)
    Q_PROPERTY(QString myProfileBgColor READ myProfileBgColor WRITE setMyProfileBgColor NOTIFY profileCustomChanged)
    Q_PROPERTY(QString myProfileBgGradientEnd READ myProfileBgGradientEnd WRITE setMyProfileBgGradientEnd NOTIFY profileCustomChanged)
    Q_PROPERTY(double myProfileBgOpacity READ myProfileBgOpacity WRITE setMyProfileBgOpacity NOTIFY profileCustomChanged)
    Q_PROPERTY(double myProfileBgBlur READ myProfileBgBlur WRITE setMyProfileBgBlur NOTIFY profileCustomChanged)
    Q_PROPERTY(QString myNameColor READ myNameColor WRITE setMyNameColor NOTIFY profileCustomChanged)
    Q_PROPERTY(QString myStatusEmoji READ myStatusEmoji WRITE setMyStatusEmoji NOTIFY profileCustomChanged)
    Q_PROPERTY(QString myStatusImageUrl READ myStatusImageUrl WRITE setMyStatusImageUrl NOTIFY profileCustomChanged)
    Q_PROPERTY(QString myAvatarFramePreset READ myAvatarFramePreset WRITE setMyAvatarFramePreset NOTIFY profileCustomChanged)
    Q_PROPERTY(QString myAvatarFrameUrl READ myAvatarFrameUrl WRITE setMyAvatarFrameUrl NOTIFY profileCustomChanged)
    Q_PROPERTY(QString myAvatarRingColor READ myAvatarRingColor WRITE setMyAvatarRingColor NOTIFY profileCustomChanged)
    Q_PROPERTY(QString myAvatarRingStyle READ myAvatarRingStyle WRITE setMyAvatarRingStyle NOTIFY profileCustomChanged)
    Q_PROPERTY(QString myBioText READ myBioText WRITE setMyBioText NOTIFY profileCustomChanged)
    Q_PROPERTY(QString myBioFont READ myBioFont WRITE setMyBioFont NOTIFY profileCustomChanged)
    Q_PROPERTY(QString myBioColor READ myBioColor WRITE setMyBioColor NOTIFY profileCustomChanged)
    Q_PROPERTY(QString myTrackTitle READ myTrackTitle WRITE setMyTrackTitle NOTIFY profileCustomChanged)
    Q_PROPERTY(QString myTrackArtist READ myTrackArtist WRITE setMyTrackArtist NOTIFY profileCustomChanged)
    Q_PROPERTY(QString myTrackUrl READ myTrackUrl WRITE setMyTrackUrl NOTIFY profileCustomChanged)
    Q_PROPERTY(QString myCustomBadgeText READ myCustomBadgeText WRITE setMyCustomBadgeText NOTIFY profileCustomChanged)
    Q_PROPERTY(QString myCustomBadgeColor READ myCustomBadgeColor WRITE setMyCustomBadgeColor NOTIFY profileCustomChanged)

    // Sync server endpoint
    Q_PROPERTY(QString syncServerUrl READ syncServerUrl WRITE setSyncServerUrl NOTIFY syncConfigChanged)

public:
    explicit ThemeEngine(const QString& configDir, QObject* parent = nullptr);

    // Getters
    QString layoutMode() const { return m_layoutMode; }
    double revolverCurve() const { return m_revolverCurve; }
    double revolverScaleTaper() const { return m_revolverScaleTaper; }
    double revolverTilt() const { return m_revolverTilt; }
    double revolverCardHeight() const { return m_revolverCardHeight; }
    double revolverRadius() const { return m_revolverRadius; }
    double revolverSpacing() const { return m_revolverSpacing; }
    double sidebarWidth() const { return m_sidebarWidth; }
    QString sidebarSide() const { return m_sidebarSide; }
    double revolverOffsetX() const { return m_revolverOffsetX; }
    QString wallpaperUrl() const { return m_wallpaperUrl; }
    QString wallpaperKind() const { return m_wallpaperKind; }
    double wallpaperDim() const { return m_wallpaperDim; }
    double wallpaperBlur() const { return m_wallpaperBlur; }
    QString shaderStyle() const { return m_shaderStyle; }
    QString chatBackdropUrl() const { return m_chatBackdropUrl; }
    double chatBackdropOpacity() const { return m_chatBackdropOpacity; }
    double chatContainerRadius() const { return m_chatContainerRadius; }
    QString colorScheme() const { return m_colorScheme; }
    bool isLight() const { return m_colorScheme == "light"; }
    bool globalBlurEnabled() const { return m_globalBlurEnabled; }
    bool liquidGlassEnabled() const { return m_liquidGlassEnabled; }
    double glassHighlight() const { return m_glassHighlight; }
    double glassRefraction() const { return m_glassRefraction; }
    double controlRadius() const { return m_controlRadius; }
    QString panelColor() const { return m_panelColor; }
    double panelOpacity() const { return m_panelOpacity; }
    double panelBlur() const { return m_panelBlur; }
    QString panelBorderColor() const { return m_panelBorderColor; }
    double panelBorderWidth() const { return m_panelBorderWidth; }
    double panelRadius() const { return m_panelRadius; }
    QString accentColor() const { return m_accentColor; }
    QString accentSecondary() const { return m_accentSecondary; }
    QString textPrimary() const { return m_textPrimary; }
    QString textSecondary() const { return m_textSecondary; }
    QString uiSurface() const { return isLight() ? "#f5f5f7" : "#161618"; }
    QString uiSurfaceAlt() const { return isLight() ? "#e8e8ed" : "#232325"; }
    QString uiBorder() const { return isLight() ? "#141418" : "#ffffff"; }
    QString uiText() const { return isLight() ? "#141418" : "#ededed"; }
    QString uiTextMuted() const { return isLight() ? "#5a5a64" : "#85858b"; }
    QString uiAccentBtnBg() const { return isLight() ? "#141418" : "#ededed"; }
    QString uiAccentBtnFg() const { return isLight() ? "#f7f7fa" : "#141415"; }
    QString bubbleInColor() const { return m_bubbleInColor; }
    double bubbleInOpacity() const { return m_bubbleInOpacity; }
    QString bubbleOutColor() const { return m_bubbleOutColor; }
    double bubbleOutOpacity() const { return m_bubbleOutOpacity; }
    QString bubbleTextInColor() const { return m_bubbleTextInColor; }
    QString bubbleTextOutColor() const { return m_bubbleTextOutColor; }
    QString bubbleBorderColor() const { return m_bubbleBorderColor; }
    double bubbleBorderWidth() const { return m_bubbleBorderWidth; }
    double bubbleRadius() const { return m_bubbleRadius; }
    bool bubbleBlurEnabled() const { return m_bubbleBlurEnabled; }
    QString replyAccentColor() const { return m_replyAccentColor; }
    QString fontFamily() const { return m_fontFamily; }
    int baseFontSize() const { return m_baseFontSize; }
    QString appTitle() const { return m_appTitle; }
    bool animationsEnabled() const { return m_animationsEnabled; }
    bool applyFriendChatTheme() const { return m_applyFriendChatTheme; }
    bool previewingFriendTheme() const { return m_previewingFriend; }
    QString activePresetName() const { return m_activePresetName; }

    QString myBannerUrl() const { return m_myBannerUrl; }
    bool myBannerIsAnimated() const { return m_myBannerIsAnimated; }
    QString myProfileBgUrl() const { return m_myProfileBgUrl; }
    QString myProfileBgColor() const { return m_myProfileBgColor; }
    QString myProfileBgGradientEnd() const { return m_myProfileBgGradientEnd; }
    double myProfileBgOpacity() const { return m_myProfileBgOpacity; }
    double myProfileBgBlur() const { return m_myProfileBgBlur; }
    QString myNameColor() const { return m_myNameColor; }
    QString myStatusEmoji() const { return m_myStatusEmoji; }
    QString myStatusImageUrl() const { return m_myStatusImageUrl; }
    QString myAvatarFramePreset() const { return m_myAvatarFramePreset; }
    QString myAvatarFrameUrl() const { return m_myAvatarFrameUrl; }
    QString myAvatarRingColor() const { return m_myAvatarRingColor; }
    QString myAvatarRingStyle() const { return m_myAvatarRingStyle; }
    QString myBioText() const { return m_myBioText; }
    QString myBioFont() const { return m_myBioFont; }
    QString myBioColor() const { return m_myBioColor; }
    QString myTrackTitle() const { return m_myTrackTitle; }
    QString myTrackArtist() const { return m_myTrackArtist; }
    QString myTrackUrl() const { return m_myTrackUrl; }
    QString myCustomBadgeText() const { return m_myCustomBadgeText; }
    QString myCustomBadgeColor() const { return m_myCustomBadgeColor; }
    QString syncServerUrl() const { return m_syncServerUrl; }

    // Setters
    void setLayoutMode(const QString& v);
    void setRevolverCurve(double v);
    void setRevolverScaleTaper(double v);
    void setRevolverTilt(double v);
    void setRevolverCardHeight(double v);
    void setRevolverRadius(double v);
    void setRevolverSpacing(double v);
    void setSidebarWidth(double v);
    void setSidebarSide(const QString& v);
    void setRevolverOffsetX(double v);
    void setWallpaperUrl(const QString& v);
    void setWallpaperKind(const QString& v);
    void setWallpaperDim(double v);
    void setWallpaperBlur(double v);
    void setShaderStyle(const QString& v);
    void setChatBackdropUrl(const QString& v);
    void setChatBackdropOpacity(double v);
    void setChatContainerRadius(double v);
    void setColorScheme(const QString& v);
    void setGlobalBlurEnabled(bool v);
    void setLiquidGlassEnabled(bool v);
    void setGlassHighlight(double v);
    void setGlassRefraction(double v);
    void setControlRadius(double v);
    void setPanelColor(const QString& v);
    void setPanelOpacity(double v);
    void setPanelBlur(double v);
    void setPanelBorderColor(const QString& v);
    void setPanelBorderWidth(double v);
    void setPanelRadius(double v);
    void setAccentColor(const QString& v);
    void setAccentSecondary(const QString& v);
    void setTextPrimary(const QString& v);
    void setTextSecondary(const QString& v);
    void setBubbleInColor(const QString& v);
    void setBubbleInOpacity(double v);
    void setBubbleOutColor(const QString& v);
    void setBubbleOutOpacity(double v);
    void setBubbleTextInColor(const QString& v);
    void setBubbleTextOutColor(const QString& v);
    void setBubbleBorderColor(const QString& v);
    void setBubbleBorderWidth(double v);
    void setBubbleRadius(double v);
    void setBubbleBlurEnabled(bool v);
    void setReplyAccentColor(const QString& v);
    void setFontFamily(const QString& v);
    void setBaseFontSize(int v);
    void setAppTitle(const QString& v);
    void setAnimationsEnabled(bool v);
    void setApplyFriendChatTheme(bool v);

    void setMyBannerUrl(const QString& v);
    void setMyBannerIsAnimated(bool v);
    void setMyProfileBgUrl(const QString& v);
    void setMyProfileBgColor(const QString& v);
    void setMyProfileBgGradientEnd(const QString& v);
    void setMyProfileBgOpacity(double v);
    void setMyProfileBgBlur(double v);
    void setMyNameColor(const QString& v);
    void setMyStatusEmoji(const QString& v);
    void setMyStatusImageUrl(const QString& v);
    void setMyAvatarFramePreset(const QString& v);
    void setMyAvatarFrameUrl(const QString& v);
    void setMyAvatarRingColor(const QString& v);
    void setMyAvatarRingStyle(const QString& v);
    void setMyBioText(const QString& v);
    void setMyBioFont(const QString& v);
    void setMyBioColor(const QString& v);
    void setMyTrackTitle(const QString& v);
    void setMyTrackArtist(const QString& v);
    void setMyTrackUrl(const QString& v);
    void setMyCustomBadgeText(const QString& v);
    void setMyCustomBadgeColor(const QString& v);
    void setSyncServerUrl(const QString& v);

    // Helpers callable from QML
    Q_INVOKABLE void applyPreset(const QString& presetId);
    Q_INVOKABLE void toggleColorScheme();
    Q_INVOKABLE QString exportThemeJson() const;
    Q_INVOKABLE bool importThemeJson(const QString& json);
    Q_INVOKABLE bool exportThemeToFile(const QString& pathOrUrl) const;
    Q_INVOKABLE bool importThemeFromFile(const QString& pathOrUrl);
    Q_INVOKABLE void applyFriendThemeTemporary(const QVariantMap& themeMap);
    Q_INVOKABLE void restoreOwnTheme();
    Q_INVOKABLE void save();
    Q_INVOKABLE void load();
    Q_INVOKABLE QVariantMap myProfileCustomizationMap(qint64 tgUserId, const QString& username, const QString& displayName) const;
    Q_INVOKABLE QColor colorWithAlpha(const QString& hexColor, double alpha) const;
    Q_INVOKABLE QString detectMediaKind(const QString& url) const;
    Q_INVOKABLE QString normalizeLocalUrl(const QString& pathOrUrl) const;

signals:
    void changed();
    void profileCustomChanged();
    void syncConfigChanged();

private:
    QJsonObject themeToJson() const;
    void applyThemeJson(const QJsonObject& obj, bool includeProfile, bool persist);

    QString m_configPath;
    bool m_previewingFriend = false;
    QJsonObject m_stashedOwnTheme;
    QString m_activePresetName = "Rei Glass";

    QString m_layoutMode = "revolver";
    double m_revolverCurve = 52.0;
    double m_revolverScaleTaper = 0.14;
    double m_revolverTilt = 8.0;
    double m_revolverCardHeight = 96.0;
    double m_revolverRadius = 48.0;
    double m_revolverSpacing = 12.0;
    double m_sidebarWidth = 0.0; // 0 = responsive auto width
    QString m_sidebarSide = "left"; // "left" | "right"
    double m_revolverOffsetX = 0.0;

    QString m_wallpaperUrl = "qrc:/presets/rei_bg.jpg";
    QString m_wallpaperKind = "image";
    double m_wallpaperDim = 0.12;
    double m_wallpaperBlur = 0.0;
    QString m_shaderStyle = "none";

    QString m_chatBackdropUrl = "qrc:/presets/chat_glass_art.jpg";
    double m_chatBackdropOpacity = 0.82;
    double m_chatContainerRadius = 28.0;

    QString m_colorScheme = "dark"; // "dark" | "light"
    bool m_globalBlurEnabled = true;
    bool m_liquidGlassEnabled = true;
    double m_glassHighlight = 0.78;
    double m_glassRefraction = 0.68;
    double m_controlRadius = 18.0;
    QString m_panelColor = "#1c1f26";
    double m_panelOpacity = 0.62;
    double m_panelBlur = 22.0;
    QString m_panelBorderColor = "#ededed";
    double m_panelBorderWidth = 1.0;
    double m_panelRadius = 16.0;
    QString m_accentColor = "#9db4dc";
    QString m_accentSecondary = "#a1a1a6";
    QString m_textPrimary = "#ededed";
    QString m_textSecondary = "#c2c9d6";

    QString m_bubbleInColor = "#191c24";
    double m_bubbleInOpacity = 0.62;
    QString m_bubbleOutColor = "#eef1f7";
    double m_bubbleOutOpacity = 0.82;
    QString m_bubbleTextInColor = "#ededed";
    QString m_bubbleTextOutColor = "#14161d";
    QString m_bubbleBorderColor = "#ededed";
    double m_bubbleBorderWidth = 0.5;
    double m_bubbleRadius = 12.0;
    bool m_bubbleBlurEnabled = false;
    QString m_replyAccentColor = "#9db4dc";

    QString m_fontFamily = "Inter";
    int m_baseFontSize = 14;
    QString m_appTitle = "Telegram";
    bool m_animationsEnabled = true;
    bool m_applyFriendChatTheme = false;

    // My custom profile card
    QString m_myBannerUrl = "qrc:/presets/bliss_banner.jpg";
    bool m_myBannerIsAnimated = false;
    QString m_myProfileBgUrl = "";
    QString m_myProfileBgColor = "#1c1c1f";
    QString m_myProfileBgGradientEnd = "#141416";
    double m_myProfileBgOpacity = 0.90;
    double m_myProfileBgBlur = 24.0;
    QString m_myNameColor = "#ededed";
    QString m_myStatusEmoji = "";
    QString m_myStatusImageUrl = "";
    QString m_myAvatarFramePreset = "corners";
    QString m_myAvatarFrameUrl = "";
    QString m_myAvatarRingColor = "#ededed";
    QString m_myAvatarRingStyle = "none";
    QString m_myBioText = "Sometimes I give myself the creeps.";
    QString m_myBioFont = "Georgia";
    QString m_myBioColor = "#d4d4d8";
    QString m_myTrackTitle = "deftones-sl..";
    QString m_myTrackArtist = "Deftones";
    QString m_myTrackUrl = "";
    QString m_myCustomBadgeText = "баланс: 7.4 gram";
    QString m_myCustomBadgeColor = "#2a2a2e";

    QString m_syncServerUrl = "http://127.0.0.1:8787";
};
