#!/usr/bin/env tclsh
# Example: CBOR to JSON conversion

source cbor.tcl

puts "=== CBOR to JSON Conversion Examples ===\n"

# Example 1: Simple API response
puts "Example 1: Simple API response"
set response [dict create \
    "status" "success" \
    "code" 200 \
    "message" "Request processed successfully" \
]
set cbor [cbor::encodeMap $response]
puts [cbor::toJSON $cbor -pretty 1]

# Example 2: User data with array
puts "\nExample 2: User profile"
set profile [dict create \
    "id" 12345 \
    "username" "alice" \
    "email" "alice@example.com" \
    "verified" true \
    "score" 98.5 \
]
set cbor [cbor::encodeMap $profile]
puts [cbor::toJSON $cbor -pretty 1]

# Example 3: Compact vs Pretty
puts "\nExample 3: Compact vs Pretty formatting"
set data [dict create "a" 1 "b" 2 "c" 3]
set cbor [cbor::encodeMap $data]
puts "Compact: [cbor::toJSON $cbor]"
puts "Pretty:"
puts [cbor::toJSON $cbor -pretty 1]

# Example 4: Binary data (base64 encoded)
puts "\nExample 4: Binary data handling"
set binary [binary format H* "48656c6c6f"]  ;# "Hello" in hex
set cbor [cbor::encodeBytes $binary]
puts "Binary as base64: [cbor::toJSON $cbor]"

# Example 5: Tagged datetime
puts "\nExample 5: Tagged values (tags stripped in JSON)"
set datetime [cbor::encodeDateTime "2024-11-22T22:00:00Z"]
puts "DateTime: [cbor::toJSON $datetime]"

set uri [cbor::encodeURI "https://example.com/api/v1"]
puts "URI: [cbor::toJSON $uri]"

# Example 6: Numbers array
puts "\nExample 6: Numeric array"
set numbers [cbor::encodeArray [list 1 2 3 5 8 13 21 34]]
puts [cbor::toJSON $numbers -pretty 1]

# Example 7: Mixed types
puts "\nExample 7: Mixed types in array"
set mixed [cbor::encodeArray [list 42 3.14 true null]]
puts [cbor::toJSON $mixed]

# Example 8: Nested map
puts "\nExample 8: Nested configuration"
set config [dict create \
    "database" [dict create \
        "host" "localhost" \
        "port" 5432 \
        "ssl" true \
    ] \
    "cache" [dict create \
        "enabled" true \
        "ttl" 3600 \
    ] \
]
set cbor [cbor::encodeMap $config]
puts [cbor::toJSON $cbor -pretty 1 -indent 4]

puts "\n=== Done ==="
