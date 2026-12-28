"""scripts/asc.py のうち、App Store Connect に繋がずに試せるところのテスト。

    python3 -m unittest discover -s scripts -p 'test_*.py'   # make test から呼ばれる
"""

import os
import sys
import tempfile
import types
import unittest

# 認証（JWT を作るところ）は試さないので、PyJWT が無い手元でも読み込めるようにする。
sys.modules.setdefault("jwt", types.ModuleType("jwt"))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import asc  # noqa: E402

JA = "・日本語の変更点です。"
EN = "- English notes."


class NotesForLocaleTests(unittest.TestCase):
    def test_japanese_page_gets_changelog(self):
        self.assertEqual(asc.notes_for_locale("ja", JA, EN), JA)

    def test_english_pages_get_english_notes(self):
        for locale in ("en-US", "en-CA", "en-GB", "en-AU"):
            with self.subTest(locale=locale):
                self.assertEqual(asc.notes_for_locale(locale, JA, EN), EN)

    def test_english_page_never_falls_back_to_japanese(self):
        self.assertIsNone(asc.notes_for_locale("en-US", JA, None))
        self.assertIsNone(asc.notes_for_locale("en-US", JA, ""))

    def test_other_locales_get_changelog(self):
        self.assertEqual(asc.notes_for_locale("fr-FR", JA, EN), JA)

    def test_nothing_to_put(self):
        self.assertIsNone(asc.notes_for_locale("ja", None, EN))
        self.assertIsNone(asc.notes_for_locale(None, None, None))


class SetWhatsNewTests(unittest.TestCase):
    """api() を差し替えて、どのロケールに何を書きに行くかを見る。"""

    def setUp(self):
        self.patched = []
        self.original_api = asc.api
        self.original_log = asc.log
        asc.log = lambda message: None

        localizations = [
            {"id": "loc-ja", "attributes": {"locale": "ja", "whatsNew": None}},
            {"id": "loc-us", "attributes": {"locale": "en-US", "whatsNew": ""}},
            {"id": "loc-ca", "attributes": {"locale": "en-CA", "whatsNew": "Written by hand."}},
        ]

        def fake_api(method, path, body=None, params=None):
            if method == "GET":
                return {"data": localizations}
            self.patched.append((path, body["data"]["attributes"]["whatsNew"]))
            return {"data": {}}

        asc.api = fake_api

    def tearDown(self):
        asc.api = self.original_api
        asc.log = self.original_log

    def test_each_locale_gets_its_own_language(self):
        asc.set_whats_new("version-1", JA, EN)
        self.assertEqual(
            self.patched,
            [
                ("/v1/appStoreVersionLocalizations/loc-ja", JA),
                ("/v1/appStoreVersionLocalizations/loc-us", EN),
            ],
        )

    def test_without_english_the_english_page_is_left_alone(self):
        asc.set_whats_new("version-1", JA)
        self.assertEqual(self.patched, [("/v1/appStoreVersionLocalizations/loc-ja", JA)])


class FindOrCreateVersionTests(unittest.TestCase):
    """api() を差し替えて、版を作るか、残っている版の番号を書き換えるかを見る。"""

    def setUp(self):
        self.calls = []
        self.versions = []
        self.original_api = asc.api
        self.original_log = asc.log
        asc.log = lambda message: None

        def fake_api(method, path, body=None, params=None):
            if method == "GET":
                wanted = (params or {}).get("filter[versionString]")
                return {
                    "data": [
                        v
                        for v in self.versions
                        if wanted is None or v["attributes"]["versionString"] == wanted
                    ]
                }
            self.calls.append((method, path, body["data"]["attributes"]))
            return {"data": {"id": "new"}}

        asc.api = fake_api

    def tearDown(self):
        asc.api = self.original_api
        asc.log = self.original_log

    def add(self, identifier, version, state):
        self.versions.append(
            {"id": identifier, "attributes": {"versionString": version, "appVersionState": state}}
        )

    def test_creates_when_nothing_is_open(self):
        self.add("old", "1.2.0", "READY_FOR_DISTRIBUTION")
        self.assertEqual(asc.find_or_create_version("app", "1.3.0", "AFTER_APPROVAL"), "new")
        self.assertEqual([c[0] for c in self.calls], ["POST"])

    def test_rejected_version_is_renumbered(self):
        self.add("old", "1.2.0", "READY_FOR_DISTRIBUTION")
        self.add("rejected", "1.3.0", "REJECTED")
        self.assertEqual(asc.find_or_create_version("app", "1.3.1", "MANUAL"), "rejected")
        self.assertEqual(
            self.calls,
            [
                (
                    "PATCH",
                    "/v1/appStoreVersions/rejected",
                    {"versionString": "1.3.1", "releaseType": "MANUAL"},
                )
            ],
        )

    def test_version_in_review_is_not_renumbered(self):
        self.add("reviewing", "1.3.0", "IN_REVIEW")
        asc.find_or_create_version("app", "1.3.1", "AFTER_APPROVAL")
        self.assertEqual([c[0] for c in self.calls], ["POST"])

    def test_same_version_is_reused(self):
        self.add("same", "1.3.0", "PREPARE_FOR_SUBMISSION")
        self.assertEqual(asc.find_or_create_version("app", "1.3.0", "AFTER_APPROVAL"), "same")
        self.assertEqual(self.calls, [])


class StateTests(unittest.TestCase):
    def setUp(self):
        self.originals = (asc.app_id, asc.find_version, asc.log)
        asc.app_id = lambda: "app"
        asc.log = lambda message: None
        asc.find_version = lambda app, version: None

    def tearDown(self):
        asc.app_id, asc.find_version, asc.log = self.originals

    def test_missing_version_is_not_live_yet(self):
        with self.assertRaises(SystemExit) as raised:
            asc.cmd_state(types.SimpleNamespace(version="1.3.0", require_live=True))
        self.assertEqual(raised.exception.code, 2)


class ReadNotesTests(unittest.TestCase):
    def test_missing_path(self):
        self.assertIsNone(asc.read_notes(None))

    def test_strips_and_treats_blank_as_missing(self):
        with tempfile.TemporaryDirectory() as directory:
            path = os.path.join(directory, "notes.md")
            with open(path, "w", encoding="utf-8") as handle:
                handle.write("\n\n")
            self.assertIsNone(asc.read_notes(path))
            with open(path, "w", encoding="utf-8") as handle:
                handle.write("\n- One line.\n\n")
            self.assertEqual(asc.read_notes(path), "- One line.")


def jpeg_size(path):
    """JPEG の幅と高さ。大きさの入った区画（SOF）まで読み進める。"""
    data = open(path, "rb").read()
    at = 2
    while data[at + 1] not in (0xC0, 0xC1, 0xC2):
        at += 2 + int.from_bytes(data[at + 2 : at + 4], "big")
    return int.from_bytes(data[at + 7 : at + 9], "big"), int.from_bytes(data[at + 5 : at + 7], "big")


class ScreenshotFilesTests(unittest.TestCase):
    def test_images_in_order_without_the_preview(self):
        with tempfile.TemporaryDirectory() as folder:
            for name in ("02-b.png", "01-a.jpg", "preview.mp4", ".DS_Store"):
                open(os.path.join(folder, name), "w").close()
            names = [os.path.basename(path) for path in asc.screenshot_files(folder)]
        self.assertEqual(names, ["01-a.jpg", "02-b.png"])

    def test_store_images_fit_the_mac_page(self):
        # 大きさが違う絵は、古い絵を消したあとの取り込みで弾かれ、ページが空のまま止まる。
        root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "marketing", "app-store")
        names = {}
        for language in ("ja", "en"):
            files = asc.screenshot_files(os.path.join(root, language))
            names[language] = [os.path.basename(path) for path in files]
            self.assertTrue(1 <= len(files) <= 10, language)
            for path in files:
                self.assertIn(jpeg_size(path), [(1280, 800), (1440, 900), (2560, 1600), (2880, 1800)], path)
        self.assertEqual(names["ja"], names["en"])


if __name__ == "__main__":
    unittest.main()
