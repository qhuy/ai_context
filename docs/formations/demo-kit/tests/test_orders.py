import unittest

from app.orders import line_total, order_total


class TestOrders(unittest.TestCase):
    def test_line_total_without_discount(self):
        self.assertEqual(line_total({"qty": 2, "unit_price": 10.0}), 20.0)

    def test_total_without_discount(self):
        lines = [{"qty": 1, "unit_price": 10.0}, {"qty": 2, "unit_price": 5.0}]
        self.assertEqual(order_total(lines), 20.0)

    def test_total_with_discounts(self):
        lines = [{"qty": 1, "unit_price": 100.0, "discount": 0.1} for _ in range(4)]
        # 4 lignes à 100 avec 10 % de remise : 360.0 attendu
        self.assertEqual(order_total(lines), 360.0)


if __name__ == "__main__":
    unittest.main()
