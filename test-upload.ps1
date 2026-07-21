# Test Upload Script
# This script tests the document upload endpoint

$baseUrl = "http://localhost:8082/api"

# First, we need to get a token
Write-Host "Please login to get a token, then paste it here:"
$token = Read-Host "Enter your Bearer token"

# Create a test file
$testContent = "This is a test file for upload verification"
$testFile = [System.Text.Encoding]::UTF8.GetBytes($testContent)
$tempFile = [System.IO.Path]::GetTempFileName()
[System.IO.File]::WriteAllBytes($tempFile, $testFile)

Write-Host "Testing upload with file: $tempFile"

# Try to upload (this will fail without proper encryption, but will show us the error)
try {
    $response = Invoke-WebRequest -Uri "$baseUrl/documents" -Method POST `
        -Headers @{ "Authorization" = "Bearer $token" } `
        -Form @{
            file = Get-Item $tempFile
            encryptedDEK = "dGVzdA=="
            ivDEK = "dGVzdA=="
            ivFile = "dGVzdA=="
            macDEK = "dGVzdA=="
            macFile = "dGVzdA=="
            senderPublicKey = "dGVzdA=="
            signature = "dGVzdA=="
        }
    Write-Host "Response: $($response.StatusCode)"
} catch {
    Write-Host "Error: $_"
    Write-Host "Response: $($_.Exception.Response)"
    if ($_.Exception.Response) {
        $reader = New-Object System.IO.StreamReader($_.Exception.Response.GetResponseStream())
        $reader.BaseStream.Position = 0
        $reader.DiscardBufferedData()
        $responseBody = $reader.ReadToEnd()
        Write-Host "Response Body: $responseBody"
    }
}

# Cleanup
Remove-Item $tempFile -ErrorAction SilentlyContinue
