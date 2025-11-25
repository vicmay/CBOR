#!/usr/bin/env tclsh

source cbor.tcl

puts "Testing CBOR to JSON conversion\n"

# Test 1: Simple values
puts "Test 1: Simple values"
set encoded [cbor::encode 42]
puts "  Integer: [cbor::toJSON $encoded]"

set encoded [cbor::encode "Hello, World!" -type text]
puts "  String: [cbor::toJSON $encoded]"

set encoded [cbor::encode true]
puts "  Boolean: [cbor::toJSON $encoded]"

set encoded [cbor::encode null]
puts "  Null: [cbor::toJSON $encoded]"

# Test 2: Arrays
puts "\nTest 2: Arrays"
set encoded [cbor::encode [list 1 2 3 4 5]]
puts "  Compact: [cbor::toJSON $encoded]"
puts "  Pretty:\n[cbor::toJSON $encoded -pretty 1]"

# Test 3: Maps
puts "\nTest 3: Maps"
set data [dict create "name" "Alice" "age" 30 "active" true]
set encoded [cbor::encode $data]
puts "  Compact: [cbor::toJSON $encoded]"
puts "  Pretty:\n[cbor::toJSON $encoded -pretty 1]"

# Test 4: Nested structures
puts "\nTest 4: Nested structures"
set user [dict create \
    "name" "Bob" \
    "age" 25 \
    "emails" [list "bob@example.com" "bob@work.com"] \
    "address" [dict create "city" "NYC" "zip" "10001"] \
]
set encoded [cbor::encode $user]
puts "  Compact: [cbor::toJSON $encoded]"
puts "  Pretty:\n[cbor::toJSON $encoded -pretty 1]"

# Test 5: Byte strings (base64 encoded in JSON)
puts "\nTest 5: Byte strings"
set bytes [binary format H* "deadbeef"]
set encoded [cbor::encodeBytes $bytes]
puts "  Base64: [cbor::toJSON $encoded]"

# Test 6: Special characters
puts "\nTest 6: Special characters"
set text "Line 1\nLine 2\tTabbed\r\nQuote: \"Hello\""
set encoded [cbor::encode $text]
puts "  Escaped: [cbor::toJSON $encoded]"

# Test 7: Tags (should be stripped in JSON)
puts "\nTest 7: Tagged values"
set encoded [cbor::encodeDateTime "2024-11-22T17:43:00Z"]
puts "  DateTime tag: [cbor::toJSON $encoded]"

# Test 8: Floats
puts "\nTest 8: Floating point"
set encoded [cbor::encode 3.14159]
puts "  Float: [cbor::toJSON $encoded]"

# Test 9: Indefinite-length array
puts "\nTest 9: Indefinite-length structures"
set encoded [cbor::encodeArray [list 1 2 3] -indefinite 1]
puts "  Indefinite array: [cbor::toJSON $encoded]"

# Test 10: Complex nested with pretty print
puts "\nTest 10: Complex nested structure (pretty)"
set complex [dict create \
    "users" [list \
        [dict create "id" 1 "name" "Alice" "active" true] \
        [dict create "id" 2 "name" "Bob" "active" false] \
    ] \
    "count" 2 \
    "metadata" [dict create "version" "1.0" "timestamp" 1234567890] \
]
set encoded [cbor::encode $complex]
puts [cbor::toJSON $encoded -pretty 1 -indent 4]

puts "\n✓ All JSON conversion tests completed!"
