package com.example.coffre_api.service;

import io.github.bucket4j.Bucket;
import io.github.bucket4j.Bandwidth;
import io.github.bucket4j.Refill;
import com.github.benmanes.caffeine.cache.Caffeine;
import com.github.benmanes.caffeine.cache.Cache;
import org.springframework.stereotype.Service;

import java.time.Duration;
import java.util.concurrent.TimeUnit;

@Service
public class RateLimitingService {

    private final Cache<String, Bucket> loginBuckets;
    private final Cache<String, Bucket> apiBuckets;
    private final Cache<String, Bucket> sensitiveBuckets;

    private final Bandwidth loginLimit;
    private final Bandwidth apiLimit;
    private final Bandwidth sensitiveLimit;

    public RateLimitingService() {
        this.loginBuckets = Caffeine.newBuilder()
                .maximumSize(10_000)
                .expireAfterAccess(1, TimeUnit.HOURS)
                .build();

        this.apiBuckets = Caffeine.newBuilder()
                .maximumSize(10_000)
                .expireAfterAccess(1, TimeUnit.HOURS)
                .build();

        this.sensitiveBuckets = Caffeine.newBuilder()
                .maximumSize(10_000)
                .expireAfterAccess(1, TimeUnit.HOURS)
                .build();

        this.loginLimit = Bandwidth.classic(5, Refill.greedy(5, Duration.ofMinutes(1)));
        this.apiLimit = Bandwidth.classic(100, Refill.greedy(100, Duration.ofMinutes(1)));
        this.sensitiveLimit = Bandwidth.classic(20, Refill.greedy(20, Duration.ofMinutes(1)));
    }

    public Bucket resolveLoginBucket(String ip) {
        return loginBuckets.get(ip, key -> Bucket.builder().addLimit(loginLimit).build());
    }

    public Bucket resolveApiBucket(String identifier) {
        return apiBuckets.get(identifier, key -> Bucket.builder().addLimit(apiLimit).build());
    }

    public Bucket resolveSensitiveBucket(String identifier) {
        return sensitiveBuckets.get(identifier, key -> Bucket.builder().addLimit(sensitiveLimit).build());
    }
}
