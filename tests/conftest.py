import pytest


@pytest.fixture(autouse=True)
def vypnute_relacie(monkeypatch):
   """Turns the one-open-test lease off: with the key from .env the tests would create
   /tmp/pisomky-relacie under the test user and silently disable it for the service.
   A test of the lease sets its own key and directory (test_relacie.py)."""
   monkeypatch.setenv('RELACIA_TAJNY_KLUC', '')
