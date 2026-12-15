import QtQuick
import QtTest
import "../../configs/quickshell/dotfiles/StatusbarApp/panel/MediaMetadata.js" as MediaMetadata

TestCase {
    id: test
    name: "MediaMetadata"

    function test_japanese_title_is_preserved() {
        compare(MediaMetadata.cleanText("  夜に駆ける  "), "夜に駆ける")
        compare(MediaMetadata.cleanText("アクマバライ feat. 雨衣、初音ミク"),
                "アクマバライ feat. 雨衣、初音ミク")
    }

    function test_other_unicode_is_preserved_and_normalized() {
        compare(MediaMetadata.cleanText("cafe\u0301 · Привет · 世界"),
                "café · Привет · 世界")
        compare(MediaMetadata.displayText("한국어 제목", "Sin título"),
                "한국어 제목")
    }

    function test_html_entities_and_control_characters_are_cleaned() {
        compare(MediaMetadata.cleanText("初音ミク &amp; 鏡音リン"),
                "初音ミク & 鏡音リン")
        compare(MediaMetadata.cleanText("A\u0000B\nC\tD"), "AB C D")
        // Una entidad fuera del rango Unicode no debe romper el título.
        compare(MediaMetadata.cleanText("曲 &#x110000; fin"), "曲 fin")
    }

    function test_empty_values_fall_back_without_touching_unicode() {
        compare(MediaMetadata.displayText("", "Sin título"), "Sin título")
        compare(MediaMetadata.displayText(null, "Sin título"), "Sin título")
        compare(MediaMetadata.displayText("日本語", "Sin título"), "日本語")
    }

    function test_flow_identity_detection_is_specific() {
        verify(MediaMetadata.isFlow("flow-desktop-beta"))
        verify(MediaMetadata.isFlow("Flow"))
        verify(!MediaMetadata.isFlow("Spotify"))
        verify(!MediaMetadata.isFlow("Overflow Player"))
    }

    function test_cjk_detection_only_matches_cjk_text() {
        verify(MediaMetadata.hasCJK("夜に駆ける"))
        verify(MediaMetadata.hasCJK("初音ミク"))
        verify(!MediaMetadata.hasCJK("Night Dancer"))
        verify(!MediaMetadata.hasCJK("café · Привет"))
        verify(!MediaMetadata.hasCJK(""))
    }

    function test_font_family_switch_preserves_other_languages() {
        compare(MediaMetadata.fontFamilyFor("夜に駆ける", "Fira Sans Semibold",
                                            "Noto Sans CJK JP"),
                "Noto Sans CJK JP")
        compare(MediaMetadata.fontFamilyFor("Night Dancer", "Fira Sans Semibold",
                                            "Noto Sans CJK JP"),
                "Fira Sans Semibold")
        compare(MediaMetadata.fontFamilyFor("Привет", "Fira Sans Semibold",
                                            "Noto Sans CJK JP"),
                "Fira Sans Semibold")
        compare(MediaMetadata.fontFamilyFor("日本語", "Fira", ""), "Fira")
    }

    function test_artwork_urls_are_supported() {
        compare(MediaMetadata.artworkUrl("https://example.test/cover.jpg"),
                "https://example.test/cover.jpg")
        compare(MediaMetadata.artworkUrl("/tmp/cover.jpg"),
                "file:///tmp/cover.jpg")
        compare(MediaMetadata.artworkUrl(""), "")
    }
}
