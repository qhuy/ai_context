import unittest

from app import payments


class TestPayments(unittest.TestCase):
    def setUp(self):
        payments.reset()

    def test_record_spend_accumulates_per_day(self):
        payments.record_spend("u1", 10.0, "2026-10-01")
        self.assertEqual(payments.record_spend("u1", 5.5, "2026-10-01"), 15.5)

    def test_days_are_independent(self):
        payments.record_spend("u1", 10.0, "2026-10-01")
        self.assertEqual(payments.spent_on("u1", "2026-10-02"), 0.0)

    def test_rejects_non_positive_amount(self):
        with self.assertRaises(ValueError):
            payments.record_spend("u1", 0, "2026-10-01")


if __name__ == "__main__":
    unittest.main()
