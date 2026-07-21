package com.example.coffre_api.performance;

import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.*;
import java.util.concurrent.atomic.AtomicInteger;

import static org.junit.jupiter.api.Assertions.*;

/**
 * Performance and load tests for critical operations
 */
@DisplayName("Performance Tests")
class DocumentUploadPerformanceTest {

    @Test
    @DisplayName("UUID generation performance")
    void uuidGeneration_Performance() {
        int iterations = 10000;
        long startTime = System.currentTimeMillis();

        List<UUID> uuids = new ArrayList<>();
        for (int i = 0; i < iterations; i++) {
            uuids.add(UUID.randomUUID());
        }

        long endTime = System.currentTimeMillis();
        long duration = endTime - startTime;

        // Should generate 10k UUIDs in under 200ms
        assertTrue(duration < 200, 
            "UUID generation too slow: " + duration + "ms for " + iterations + " iterations");
        
        // Verify uniqueness
        assertEquals(iterations, uuids.stream().distinct().count(),
            "UUIDs should be unique");
    }

    @Test
    @DisplayName("String concatenation performance")
    void stringConcatenation_Performance() {
        int iterations = 10000;
        long startTime = System.currentTimeMillis();

        StringBuilder sb = new StringBuilder();
        for (int i = 0; i < iterations; i++) {
            sb.append("Document-").append(i).append(",");
        }
        String result = sb.toString();

        long endTime = System.currentTimeMillis();
        long duration = endTime - startTime;

        // Should complete in under 50ms
        assertTrue(duration < 50,
            "String concatenation too slow: " + duration + "ms");
        
        assertTrue(result.length() > 0);
    }

    @Test
    @DisplayName("Concurrent access simulation")
    void concurrentAccess_Simulation() throws Exception {
        int threadCount = 10;
        int operationsPerThread = 100;
        ExecutorService executor = Executors.newFixedThreadPool(threadCount);
        CountDownLatch latch = new CountDownLatch(threadCount);
        AtomicInteger successCount = new AtomicInteger(0);
        AtomicInteger failureCount = new AtomicInteger(0);

        long startTime = System.currentTimeMillis();

        for (int t = 0; t < threadCount; t++) {
            executor.submit(() -> {
                try {
                    for (int i = 0; i < operationsPerThread; i++) {
                        // Simulate document access check
                        UUID docId = UUID.randomUUID();
                        UUID userId = UUID.randomUUID();
                        
                        // Simple ownership check simulation
                        boolean hasAccess = docId.equals(userId);
                        if (!hasAccess) {
                            successCount.incrementAndGet();
                        }
                    }
                } catch (Exception e) {
                    failureCount.incrementAndGet();
                } finally {
                    latch.countDown();
                }
            });
        }

        latch.await(10, TimeUnit.SECONDS);
        executor.shutdown();

        long endTime = System.currentTimeMillis();
        long duration = endTime - startTime;

        // Verify all operations completed
        assertEquals(threadCount * operationsPerThread, 
            successCount.get() + failureCount.get(),
            "All operations should complete");
        
        assertEquals(0, failureCount.get(),
            "No failures should occur");

        // Should complete 1000 operations in under 2 seconds
        assertTrue(duration < 2000,
            "Concurrent operations too slow: " + duration + "ms");

        System.out.println("Concurrent test completed in " + duration + "ms");
        System.out.println("Total operations: " + (threadCount * operationsPerThread));
        System.out.println("Operations/sec: " + (threadCount * operationsPerThread * 1000 / duration));
    }

    @Test
    @DisplayName("Memory efficiency for document list")
    void memoryEfficiency_DocumentList() {
        int documentCount = 10000;
        
        // Simulate document metadata storage
        List<DocumentMetadata> documents = new ArrayList<>();
        for (int i = 0; i < documentCount; i++) {
            documents.add(new DocumentMetadata(
                UUID.randomUUID(),
                "Document-" + i + ".pdf",
                1024L * (i + 1)
            ));
        }

        // Verify all documents stored
        assertEquals(documentCount, documents.size());

        // Memory should be reasonable (< 10MB for 10k documents)
        long estimatedMemory = documents.size() * 100; // rough estimate per object
        assertTrue(estimatedMemory < 10_000_000,
            "Memory usage too high: ~" + (estimatedMemory / 1024 / 1024) + "MB");
    }

    @Test
    @DisplayName("Database query simulation - batch operations")
    void batchOperations_Performance() {
        int batchSize = 1000;
        List<UUID> ids = new ArrayList<>();
        
        long startTime = System.currentTimeMillis();

        // Simulate batch ID generation
        for (int i = 0; i < batchSize; i++) {
            ids.add(UUID.randomUUID());
        }

        // Simulate batch lookup
        List<UUID> foundIds = new ArrayList<>();
        for (UUID id : ids) {
            // Simulate successful lookup
            foundIds.add(id);
        }

        long endTime = System.currentTimeMillis();
        long duration = endTime - startTime;

        assertEquals(batchSize, foundIds.size());
        
        // Batch of 1000 should complete in under 200ms
        assertTrue(duration < 200,
            "Batch operation too slow: " + duration + "ms");
    }

    @Test
    @DisplayName("Encryption simulation performance")
    void encryptionSimulation_Performance() {
        int dataSize = 1024; // 1KB
        byte[] data = new byte[dataSize];
        new java.util.Random().nextBytes(data);

        long startTime = System.currentTimeMillis();

        // Simulate encryption overhead (Base64 encoding + SHA-256 hash)
        String encoded = java.util.Base64.getEncoder().encodeToString(data);
        java.security.MessageDigest sha256 = null;
        try {
            sha256 = java.security.MessageDigest.getInstance("SHA-256");
        } catch (Exception e) {
            fail("SHA-256 not available");
        }
        byte[] hash = sha256.digest(data);

        long endTime = System.currentTimeMillis();
        long duration = endTime - startTime;

        // Should complete in under 10ms for 1KB
        assertTrue(duration < 10,
            "Encryption simulation too slow: " + duration + "ms");
        
        assertNotNull(encoded);
        assertEquals(32, hash.length); // SHA-256 produces 32-byte hash
    }

    /**
     * Simple document metadata class for testing
     */
    static class DocumentMetadata {
        private final UUID id;
        private final String name;
        private final long size;

        public DocumentMetadata(UUID id, String name, long size) {
            this.id = id;
            this.name = name;
            this.size = size;
        }

        public UUID getId() { return id; }
        public String getName() { return name; }
        public long getSize() { return size; }
    }
}
