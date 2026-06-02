package com.example.order;

public class OrderService {
    public DiscountResult calculateDiscount(Order order) {
        if (order == null) {
            throw new IllegalArgumentException("order is required");
        }
        if (order.amountYuan() < 0) {
            throw new IllegalArgumentException("amount must be non-negative");
        }
        if (order.couponApplied()) {
            return new DiscountResult(0, "coupon already applied");
        }
        if (!"VIP".equals(order.customerLevel())) {
            return new DiscountResult(0, "not vip");
        }
        if (order.amountYuan() > 100) {
            return new DiscountResult(10, "vip threshold matched");
        }
        return new DiscountResult(0, "vip threshold not matched");
    }
}

