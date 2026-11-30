"""Offline tests for validation and routing: python -m unittest test_main (inside function/).

Requires: pip install -r requirements.txt
"""

import unittest
import uuid
from unittest import mock

import main


class FakeRequest:
    def __init__(self, method="GET", path="/", body=None):
        self.method = method
        self.path = path
        self._body = body

    def get_json(self, silent=False):
        return self._body


class ValidateTest(unittest.TestCase):
    def test_ok(self):
        vid = str(uuid.uuid4())
        self.assertEqual(main.validate({"visitorId": vid, "nick": "  Żaneta   K "}), (vid, "Żaneta K"))

    def test_bad_nick(self):
        vid = str(uuid.uuid4())
        for nick in ["", " ", "x" * 21, "<script>", "a@b"]:
            with self.assertRaises(ValueError):
                main.validate({"visitorId": vid, "nick": nick})

    def test_bad_id(self):
        with self.assertRaises(ValueError):
            main.validate({"visitorId": "not-a-uuid", "nick": "Ania"})
        with self.assertRaises(ValueError):
            main.validate(None)


class RoutingTest(unittest.TestCase):
    def test_options(self):
        body, status, headers = main.api(FakeRequest("OPTIONS", "/visit"))
        self.assertEqual(status, 204)
        self.assertIn("Access-Control-Allow-Origin", headers)

    def test_unknown_path(self):
        self.assertEqual(main.api(FakeRequest("GET", "/nothing"))[1], 404)

    def test_visit_wrong_method(self):
        self.assertEqual(main.api(FakeRequest("GET", "/visit"))[1], 405)

    def test_visit_bad_input(self):
        self.assertEqual(main.api(FakeRequest("POST", "/visit", {"nick": "Ania"}))[1], 400)

    def test_server_error_keeps_cors(self):
        with mock.patch.object(main, "read_stats", side_effect=RuntimeError("firestore")):
            body, status, headers = main.api(FakeRequest("GET", "/stats"))
        self.assertEqual(status, 500)
        self.assertIn("Access-Control-Allow-Origin", headers)
        self.assertIn("error", body)

    def test_visit_ok(self):
        stats = {"views": 1, "participants": 1, "nicks": ["Ania"]}
        with mock.patch.object(main, "save_visit") as save, mock.patch.object(main, "read_stats", return_value=stats):
            body, status, _ = main.api(FakeRequest("POST", "/visit/", {"visitorId": str(uuid.uuid4()), "nick": "Ania"}))
        self.assertEqual(status, 200)
        self.assertEqual(body, stats)
        save.assert_called_once()


if __name__ == "__main__":
    unittest.main()
