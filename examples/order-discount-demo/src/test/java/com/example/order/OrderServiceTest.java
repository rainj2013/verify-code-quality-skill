package com.example.order;

public class OrderServiceTest {
    public static void main(String[] args) {
        OrderServiceTest test = new OrderServiceTest();
        test.vipAtExactly100DoesNotReceiveDiscount();
        test.vipAbove100ReceivesDiscount();
        test.nonVipDoesNotReceiveDiscount();
        test.couponOrderDoesNotStackDiscount();
        test.negativeAmountIsRejected();
    }

    void vipAtExactly100DoesNotReceiveDiscount() {
        DiscountResult result = new OrderService().calculateDiscount(new Order("VIP", 100, false));
        assertEquals(0, result.discountYuan(), "VIP order at exactly 100 should not receive discount");
    }

    void vipAbove100ReceivesDiscount() {
        DiscountResult result = new OrderService().calculateDiscount(new Order("VIP", 101, false));
        assertEquals(10, result.discountYuan(), "VIP order above 100 should receive discount");
    }

    void nonVipDoesNotReceiveDiscount() {
        DiscountResult result = new OrderService().calculateDiscount(new Order("REGULAR", 200, false));
        assertEquals(0, result.discountYuan(), "Regular customer should not receive VIP discount");
    }

    void couponOrderDoesNotStackDiscount() {
        DiscountResult result = new OrderService().calculateDiscount(new Order("VIP", 200, true));
        assertEquals(0, result.discountYuan(), "Coupon and VIP discount should not stack");
    }

    void negativeAmountIsRejected() {
        try {
            new OrderService().calculateDiscount(new Order("VIP", -1, false));
            throw new AssertionError("Negative amount should be rejected");
        } catch (IllegalArgumentException expected) {
            assertEquals("amount must be non-negative", expected.getMessage(), "Exception message");
        }
    }

    private static void assertEquals(Object expected, Object actual, String message) {
        if (!expected.equals(actual)) {
            throw new AssertionError(message + ". expected=" + expected + ", actual=" + actual);
        }
    }
}

