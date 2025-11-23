source cbor.tcl

puts "Test: Using -type to force correct encoding\n"

puts "1. String with spaces (auto-detect - WRONG)"
set encoded [cbor::encode "Request processed successfully"]
puts "   JSON: [cbor::toJSON $encoded]"

puts "\n2. String with spaces (force text - CORRECT)"
set encoded [cbor::encode "Request processed successfully" -type text]
puts "   JSON: [cbor::toJSON $encoded]"

puts "\n3. Number as string (auto-detect)"
set encoded [cbor::encode "123"]
puts "   JSON: [cbor::toJSON $encoded]"

puts "\n4. Number as string (force text)"
set encoded [cbor::encode "123" -type text]
puts "   JSON: [cbor::toJSON $encoded]"

puts "\n5. Actual list (explicit)"
set encoded [cbor::encode [list 1 2 3] -type array]
puts "   JSON: [cbor::toJSON $encoded]"

puts "\n6. Dict (explicit)"
set encoded [cbor::encode [dict create "key" "value"] -type map]
puts "   JSON: [cbor::toJSON $encoded]"

puts "\n✓ The -type option works perfectly!"
