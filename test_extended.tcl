#!/usr/bin/env tclsh
# Extended test suite for CBOR package - testing new features

# Add current directory to auto_path to find the package
lappend auto_path [file dirname [info script]]

package require cbor

# Test counter
set testNum 0
set passCount 0
set failCount 0

proc test {name script expected} {
    global testNum passCount failCount
    incr testNum
    
    puts -nonewline "Test $testNum: $name ... "
    
    if {[catch {uplevel 1 $script} result]} {
        puts "ERROR: $result"
        incr failCount
        return
    }
    
    if {$result eq $expected} {
        puts "PASS"
        incr passCount
    } else {
        puts "FAIL"
        puts "  Expected: $expected"
        puts "  Got:      $result"
        incr failCount
    }
}

proc testRoundtrip {name value args} {
    global testNum passCount failCount
    incr testNum
    
    puts -nonewline "Test $testNum: $name (roundtrip) ... "
    
    if {[catch {
        set encoded [cbor::encode $value {*}$args]
        set decoded [cbor::decode $encoded]
    } result]} {
        puts "ERROR: $result"
        incr failCount
        return
    }
    
    if {$decoded eq $value} {
        puts "PASS"
        incr passCount
    } else {
        puts "FAIL"
        puts "  Original: $value"
        puts "  Decoded:  $decoded"
        incr failCount
    }
}

proc testBinary {name value expectedHex args} {
    global testNum passCount failCount
    incr testNum
    
    puts -nonewline "Test $testNum: $name (binary) ... "
    
    if {[catch {
        set encoded [cbor::encode $value {*}$args]
        set hex [binary encode hex $encoded]
    } result]} {
        puts "ERROR: $result"
        incr failCount
        return
    }
    
    if {$hex eq $expectedHex} {
        puts "PASS"
        incr passCount
    } else {
        puts "FAIL"
        puts "  Expected: $expectedHex"
        puts "  Got:      $hex"
        incr failCount
    }
}

puts "=== CBOR Extended Features Test Suite ==="
puts ""

# Test tag encoding
puts "--- Tag Encoding Tests ---"
testBinary "Tag 0 with string" "2024-11-22T17:43:00Z" "c074323032342d31312d32325431373a34333a30305a" -tag 0
# Note: 1700000000 = 0x6553F100 in hex
testBinary "Tag 1 with integer" 1700000000 "c11a6553f100" -tag 1
# Note: "https://example.com" has 19 chars = 0x13
testBinary "Tag 32 with URI" "https://example.com" "d8207368747470733a2f2f6578616d706c652e636f6d" -tag 32

puts ""

# Test semantic tag helpers
puts "--- Semantic Tag Helpers ---"
test "encodeDateTime" {binary encode hex [cbor::encodeDateTime "2024-11-22T00:00:00Z"]} "c074323032342d31312d32325430303a30303a30305a"
test "encodeEpoch" {binary encode hex [cbor::encodeEpoch 1234567890]} "c11a499602d2"
# "http://test.com" = 15 chars = 0x6f prefix for text string
test "encodeURI" {binary encode hex [cbor::encodeURI "http://test.com"]} "d8206f687474703a2f2f746573742e636f6d"

puts ""

# Test tag preservation
puts "--- Tag Preservation Tests ---"
test "Preserve tag 1" {
    set encoded [cbor::encode 42 -tag 1]
    set decoded [cbor::decode $encoded -preservetags 1]
    dict get $decoded __tag__
} "1"

test "Preserve tag value" {
    set encoded [cbor::encode 42 -tag 1]
    set decoded [cbor::decode $encoded -preservetags 1]
    dict get $decoded __value__
} "42"

puts ""

# Test type hints
puts "--- Type Hint Tests ---"
testBinary "Force text type" "123" "63313233" -type text
testBinary "Force integer type" 123 "187b" -type integer
testBinary "Force float type" 1.0 "fb3ff0000000000000" -type float

puts ""

# Test byte string encoding
puts "--- Byte String Tests ---"
test "encodeBytes function" {
    set data "\x01\x02\x03\x04"
    binary encode hex [cbor::encodeBytes $data]
} "4401020304"

test "Binary flag" {
    set data "test"
    binary encode hex [cbor::encode $data -binary 1]
} "4474657374"

puts ""

# Test indefinite-length encoding
puts "--- Indefinite-Length Encoding Tests ---"
test "Indefinite array" {
    set encoded [cbor::encodeArray [list 1 2 3] -indefinite 1]
    binary encode hex $encoded
} "9f010203ff"

test "Indefinite map" {
    set encoded [cbor::encodeMap [dict create "a" 1] -indefinite 1]
    binary encode hex $encoded
} "bf616101ff"

# Test indefinite-length decoding
test "Decode indefinite array" {
    set data [binary decode hex "9f010203ff"]
    cbor::decode $data
} "1 2 3"

test "Decode indefinite map" {
    set data [binary decode hex "bf616101616202ff"]
    cbor::decode $data
} "a 1 b 2"

puts ""

# Test canonical encoding
puts "--- Canonical Encoding Tests ---"
test "Canonical map key ordering" {
    # Keys should be sorted by encoded byte length, then lexicographically
    # "a" (0x6161) < "z" (0x617a) < "aa" (0x626161)
    set dict [dict create "z" 1 "a" 2 "aa" 3]
    set encoded [cbor::encode $dict -canonical 1]
    binary encode hex $encoded
} "a3616102617a0162616103"

puts ""

# Test diagnostic notation
puts "--- Diagnostic Notation Tests ---"
test "Diagnostic integer" {
    set encoded [cbor::encode 42]
    cbor::toDiagnostic $encoded
} "42"

test "Diagnostic string" {
    set encoded [cbor::encode "hello"]
    cbor::toDiagnostic $encoded
} "\"hello\""

test "Diagnostic array" {
    set encoded [cbor::encode [list 1 2 3]]
    cbor::toDiagnostic $encoded
} "\[1, 2, 3\]"

test "Diagnostic map" {
    set encoded [cbor::encodeMap [dict create "a" 1]]
    cbor::toDiagnostic $encoded
} "{\"a\": 1}"

test "Diagnostic tag" {
    set encoded [cbor::encode 42 -tag 1]
    cbor::toDiagnostic $encoded
} "1(42)"

test "Diagnostic indefinite array" {
    set encoded [cbor::encodeArray [list 1 2] -indefinite 1]
    cbor::toDiagnostic $encoded
} "\[_ 1, 2\]"

puts ""

# Test validation
puts "--- Validation Tests ---"
test "Validate valid CBOR" {
    set encoded [cbor::encode "test"]
    cbor::validate $encoded
} "1"

test "Validate invalid CBOR" {
    # This will actually decode as integer 105 ('i' in ASCII)
    # So we need a truly invalid CBOR sequence
    cbor::validate "\xff\xff\xff"
} "0"

puts ""

# Test utility functions
puts "--- Utility Function Tests ---"
test "sizeof" {
    # Integer 42 encodes as 0x182a (2 bytes: 0x18 for uint8 follows, 0x2a = 42)
    set encoded [cbor::encode 42]
    cbor::sizeof $encoded
} "2"

test "isSelfDescribing true" {
    set encoded [cbor::encodeSelfDescribe "test"]
    cbor::isSelfDescribing $encoded
} "1"

test "isSelfDescribing false" {
    set encoded [cbor::encode "test"]
    cbor::isSelfDescribing $encoded
} "0"

puts ""

# Test complex combinations
puts "--- Complex Combination Tests ---"
test "Tagged array with type hint" {
    set encoded [cbor::encode [list 1 2 3] -tag 42 -type array]
    set decoded [cbor::decode $encoded -preservetags 1]
    dict get $decoded __tag__
} "42"

test "Canonical indefinite array" {
    # Note: indefinite arrays don't need canonical ordering
    set encoded [cbor::encodeArray [list 1 2 3] -indefinite 1]
    set decoded [cbor::decode $encoded]
    llength $decoded
} "3"

puts ""

# Test encodeTagged function
puts "--- encodeTagged Function Tests ---"
test "encodeTagged basic" {
    binary encode hex [cbor::encodeTagged 5 "test"]
} "c56474657374"

test "encodeTagged with integer" {
    # Tag 100 = 0xd864, integer 42 = 0x182a
    binary encode hex [cbor::encodeTagged 100 42]
} "d864182a"

puts ""

# Test self-describing CBOR
puts "--- Self-Describing CBOR Tests ---"
test "encodeSelfDescribe" {
    set encoded [cbor::encodeSelfDescribe [list 1 2 3]]
    # Tag 55799 = 0xd9d9f7
    string range [binary encode hex $encoded] 0 5
} "d9d9f7"

test "Self-describe roundtrip" {
    set original [list 1 2 3]
    set encoded [cbor::encodeSelfDescribe $original]
    set decoded [cbor::decode $encoded]
    set decoded
} "1 2 3"

puts ""

# Test byte string vs text string
puts "--- Byte String vs Text String Tests ---"
test "Text string encoding" {
    binary encode hex [cbor::encode "hello"]
} "6568656c6c6f"

test "Byte string encoding" {
    binary encode hex [cbor::encodeBytes "hello"]
} "4568656c6c6f"

test "Text vs bytes different major type" {
    set text [cbor::encode "test"]
    set bytes [cbor::encodeBytes "test"]
    expr {$text ne $bytes}
} "1"

puts ""

# Summary
puts "=== Test Summary ==="
puts "Total tests: $testNum"
puts "Passed: $passCount"
puts "Failed: $failCount"

if {$failCount == 0} {
    puts "\nAll extended tests passed! ✓"
    exit 0
} else {
    puts "\nSome tests failed."
    exit 1
}
