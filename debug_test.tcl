source cbor.tcl

puts "Test 1: Auto-detect string with spaces"
set encoded [cbor::encode "Request processed successfully"]
puts "Hex: [binary encode hex $encoded]"
puts "Diagnostic: [cbor::toDiagnostic $encoded]"
puts "JSON: [cbor::toJSON $encoded]"

puts "\nTest 2: Explicit text encoding"
set encoded [cbor::encodeText "Request processed successfully"]
puts "Hex: [binary encode hex $encoded]"
puts "Diagnostic: [cbor::toDiagnostic $encoded]"
puts "JSON: [cbor::toJSON $encoded]"

puts "\nTest 3: Actual array"
set encoded [cbor::encodeArray [list "Request" "processed" "successfully"]]
puts "Hex: [binary encode hex $encoded]"
puts "Diagnostic: [cbor::toDiagnostic $encoded]"
puts "JSON: [cbor::toJSON $encoded]"
