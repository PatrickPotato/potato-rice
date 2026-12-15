#!/usr/bin/env python3
"""Pruebas del resolutor de portadas para pistas de Flow."""

from __future__ import annotations

import contextlib
import importlib.machinery
import importlib.util
import io
import json
import os
import tempfile
import unittest
from pathlib import Path
from unittest import mock

SCRIPT = Path(__file__).resolve().parents[1] \
    / "configs" / "dotfiles" / "scripts" / "dotfiles-flow-artwork"
LOADER = importlib.machinery.SourceFileLoader("flow_artwork", str(SCRIPT))
SPEC = importlib.util.spec_from_loader(LOADER.name, LOADER)
flow_artwork = importlib.util.module_from_spec(SPEC)
assert SPEC.loader is not None
SPEC.loader.exec_module(flow_artwork)

JAPANESE_RESULT = {
    "trackName": "アクマバライ (feat. 雨衣 & 初音ミク)",
    "artistName": "うちのボカロは様子がおかしい",
    "collectionName": "アクマバライ (feat. 雨衣 & 初音ミク) - Single",
    "artworkUrl100": "https://is1-ssl.mzstatic.com/image/thumb/cover/100x100bb.jpg",
}
COVER_RESULT = {
    "trackName": "夜に駆ける",
    "artistName": "YOASOBI",
    "collectionName": "THE BOOK",
    "artworkUrl100": "https://is1-ssl.mzstatic.com/image/thumb/cover/100x100bb.jpg",
}


class FlowArtworkTests(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.env = mock.patch.dict(
            os.environ, {"DOTFILES_FLOW_ARTWORK_CACHE": self.tmp.name})
        self.env.start()
        self.addCleanup(self.env.stop)
        self.rate = mock.patch.object(
            flow_artwork, "rate_limit", lambda: contextlib.nullcontext())
        self.rate.start()
        self.addCleanup(self.rate.stop)

    def test_normalize_preserves_cjk_and_folds_unicode(self) -> None:
        self.assertEqual(flow_artwork.normalize("  夜に駆ける  "), "夜に駆ける")
        self.assertEqual(flow_artwork.normalize("cafe\u0301"), "café")
        self.assertEqual(flow_artwork.normalize("ＡＢＣ・夜"), "abc 夜")

    def test_clean_title_removes_youtube_noise_and_html_entities(self) -> None:
        cleaned = flow_artwork.clean_title(
            "初音ミク &amp; 鏡音リン [Official Video]")
        self.assertEqual(cleaned, "初音ミク & 鏡音リン")

    def test_square_artwork_upgrades_itunes_size(self) -> None:
        self.assertEqual(
            flow_artwork.square_artwork_url(
                "https://is1-ssl.mzstatic.com/image/thumb/cover/100x100bb.jpg"),
            "https://is1-ssl.mzstatic.com/image/thumb/cover/600x600bb.jpg")
        self.assertEqual(flow_artwork.square_artwork_url("file:///tmp/a.jpg"), "")

    def test_selects_the_original_artist_over_a_cover(self) -> None:
        cover = dict(COVER_RESULT)
        cover["artistName"] = "Otro artista"
        selected = flow_artwork.select_result(
            [cover, COVER_RESULT], "夜に駆ける", "YOASOBI", "THE BOOK")
        self.assertIs(selected, COVER_RESULT)

    def test_accepts_strong_japanese_match_when_flow_artist_is_a_channel(self) -> None:
        selected = flow_artwork.select_result(
            [JAPANESE_RESULT],
            "アクマバライ feat. 雨衣, Gemini, ミク / “Exorcist” ft. Ui, Gemini (TTS), Miku",
            "Something's off with my Vocaloid",
            "",
        )
        self.assertIs(selected, JAPANESE_RESULT)

    def test_resolve_uses_cache_and_returns_square_cover(self) -> None:
        with mock.patch.object(
                flow_artwork, "fetch_itunes", return_value=[COVER_RESULT]) as fetch:
            url = flow_artwork.resolve("夜に駆ける", "YOASOBI", "THE BOOK")
            self.assertTrue(url.endswith("/600x600bb.jpg"))
            self.assertEqual(fetch.call_count, 1)

            again = flow_artwork.resolve("夜に駆ける", "YOASOBI", "THE BOOK")
            self.assertEqual(again, url)
            self.assertEqual(fetch.call_count, 1, "la segunda vez debe usar caché")

    def test_no_result_is_cached_and_falls_back_to_empty(self) -> None:
        with mock.patch.object(
                flow_artwork, "fetch_itunes", return_value=[]) as fetch:
            self.assertEqual(flow_artwork.resolve("Pista inexistente", "", ""), "")
            self.assertEqual(flow_artwork.resolve("Pista inexistente", "", ""), "")
            self.assertEqual(fetch.call_count, 1)

    def test_network_error_returns_empty_without_breaking(self) -> None:
        with mock.patch.object(
                flow_artwork, "fetch_itunes",
                side_effect=flow_artwork.urllib.error.URLError("sin red")):
            self.assertEqual(flow_artwork.resolve("夜に駆ける", "YOASOBI", ""), "")

    def test_itunes_uses_japanese_storefront_for_cjk_titles(self) -> None:
        response = io.BytesIO(
            json.dumps({"resultCount": 1, "results": [JAPANESE_RESULT]}).encode())
        with mock.patch.object(
                flow_artwork.urllib.request, "urlopen", return_value=response) as open_:
            flow_artwork.fetch_itunes("アクマバライ", "アクマバライ")
        request = open_.call_args.args[0]
        self.assertIn("country=JP", request.full_url)


if __name__ == "__main__":
    unittest.main(verbosity=2)
