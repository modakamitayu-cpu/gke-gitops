import unittest
from server import response
class TestAPI(unittest.TestCase):
    def test_health(self): self.assertEqual(response('/healthz'), (200, {'status': 'ok'}))
    def test_ready(self): self.assertEqual(response('/readyz')[0], 200)
    def test_home(self): self.assertEqual(response('/')[0], 200)
    def test_missing(self): self.assertEqual(response('/missing')[0], 404)
