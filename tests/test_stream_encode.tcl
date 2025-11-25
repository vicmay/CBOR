#!/usr/bin/env tclsh

source cbor.tcl

puts "Streaming encode tests\n"

proc test_basic_values {} {
    puts "Test 1: Basic value streaming"
    set fp [open "encode_basic.cbor" wb]
    fconfigure $fp -translation binary
    
    set enc [cbor::streamEncoderCreate $fp]
    cbor::streamEncodeValue enc 42
    cbor::streamEncodeValue enc "hello" -type text
    cbor::streamEncodeValue enc true
    cbor::streamEncoderClose enc
    close $fp
    
    # Verify by decoding
    set fp [open "encode_basic.cbor" rb]
    fconfigure $fp -translation binary
    set dec [cbor::streamDecoderCreate $fp]
    
    set v1 [cbor::streamDecodeNext dec]
    set v2 [cbor::streamDecodeNext dec]
    set v3 [cbor::streamDecodeNext dec]
    
    if {$v1 == 42 && $v2 eq "hello" && $v3 eq "true"} {
        puts "  ✓ Basic values encoded correctly"
    } else {
        puts "  ✗ ERROR: values mismatch: $v1, $v2, $v3"
    }
    
    cbor::streamDecoderClose dec
    close $fp
}

proc test_indefinite_array {} {
    puts "\nTest 2: Indefinite-length array"
    set fp [open "encode_array.cbor" wb]
    fconfigure $fp -translation binary
    
    set enc [cbor::streamEncoderCreate $fp]
    cbor::streamEncodeArrayStart enc -indefinite 1
    for {set i 1} {$i <= 5} {incr i} {
        cbor::streamEncodeArrayItem enc $i
    }
    cbor::streamEncodeBreak enc
    cbor::streamEncoderClose enc
    close $fp
    
    # Verify
    set fp [open "encode_array.cbor" rb]
    fconfigure $fp -translation binary
    set dec [cbor::streamDecoderCreate $fp]
    set arr [cbor::streamDecodeNext dec]
    
    if {[llength $arr] == 5 && [lindex $arr 0] == 1 && [lindex $arr 4] == 5} {
        puts "  ✓ Indefinite array encoded correctly"
    } else {
        puts "  ✗ ERROR: array mismatch: $arr"
    }
    
    cbor::streamDecoderClose dec
    close $fp
}

proc test_indefinite_map {} {
    puts "\nTest 3: Indefinite-length map"
    set fp [open "encode_map.cbor" wb]
    fconfigure $fp -translation binary
    
    set enc [cbor::streamEncoderCreate $fp]
    cbor::streamEncodeMapStart enc -indefinite 1
    cbor::streamEncodeMapPair enc "name" "Alice"
    cbor::streamEncodeMapPair enc "age" 30
    cbor::streamEncodeMapPair enc "active" true
    cbor::streamEncodeBreak enc
    cbor::streamEncoderClose enc
    close $fp
    
    # Verify
    set fp [open "encode_map.cbor" rb]
    fconfigure $fp -translation binary
    set dec [cbor::streamDecoderCreate $fp]
    set map [cbor::streamDecodeNext dec]
    
    if {[dict exists $map name] && [dict get $map name] eq "Alice" && [dict get $map age] == 30} {
        puts "  ✓ Indefinite map encoded correctly"
    } else {
        puts "  ✗ ERROR: map mismatch: $map"
    }
    
    cbor::streamDecoderClose dec
    close $fp
}

proc test_nested_structures {} {
    puts "\nTest 4: Nested indefinite structures"
    set fp [open "encode_nested.cbor" wb]
    fconfigure $fp -translation binary
    
    set enc [cbor::streamEncoderCreate $fp]
    
    # Outer map
    cbor::streamEncodeMapStart enc -indefinite 1
    
    # users: [array of maps]
    cbor::streamEncodeValue enc "users" -type text
    cbor::streamEncodeArrayStart enc -indefinite 1
    
    # User 1
    cbor::streamEncodeValue enc [dict create id 1 name "Alice"]
    
    # User 2
    cbor::streamEncodeValue enc [dict create id 2 name "Bob"]
    
    cbor::streamEncodeBreak enc  ;# End users array
    
    # count: 2
    cbor::streamEncodeMapPair enc "count" 2
    
    cbor::streamEncodeBreak enc  ;# End outer map
    
    cbor::streamEncoderClose enc
    close $fp
    
    # Verify
    set fp [open "encode_nested.cbor" rb]
    fconfigure $fp -translation binary
    set dec [cbor::streamDecoderCreate $fp]
    set data [cbor::streamDecodeNext dec]
    
    set users [dict get $data users]
    if {[llength $users] == 2 && [dict get $data count] == 2} {
        puts "  ✓ Nested structures encoded correctly"
    } else {
        puts "  ✗ ERROR: nested structure mismatch"
    }
    
    cbor::streamDecoderClose dec
    close $fp
}

proc test_large_stream {} {
    puts "\nTest 5: Large streaming dataset"
    set fp [open "encode_large.cbor" wb]
    fconfigure $fp -translation binary
    
    set enc [cbor::streamEncoderCreate $fp]
    cbor::streamEncodeArrayStart enc -indefinite 1
    
    # Stream 1000 items
    for {set i 0} {$i < 1000} {incr i} {
        cbor::streamEncodeArrayItem enc [dict create \
            id $i \
            value [expr {$i * 2}] \
            name "Item$i" \
        ]
    }
    
    cbor::streamEncodeBreak enc
    cbor::streamEncoderClose enc
    close $fp
    
    # Verify
    set fp [open "encode_large.cbor" rb]
    fconfigure $fp -translation binary
    set dec [cbor::streamDecoderCreate $fp]
    set arr [cbor::streamDecodeNext dec]
    
    if {[llength $arr] == 1000} {
        set first [lindex $arr 0]
        set last [lindex $arr end]
        if {[dict get $first id] == 0 && [dict get $last id] == 999} {
            puts "  ✓ Large stream (1000 items) encoded correctly"
        } else {
            puts "  ✗ ERROR: large stream data mismatch"
        }
    } else {
        puts "  ✗ ERROR: expected 1000 items, got [llength $arr]"
    }
    
    cbor::streamDecoderClose dec
    close $fp
}

proc test_mixed_definite_indefinite {} {
    puts "\nTest 6: Mixed definite and indefinite encoding"
    set fp [open "encode_mixed.cbor" wb]
    fconfigure $fp -translation binary
    
    set enc [cbor::streamEncoderCreate $fp]
    
    # Definite array as a value
    cbor::streamEncodeValue enc [list 1 2 3]
    
    # Indefinite map
    cbor::streamEncodeMapStart enc -indefinite 1
    cbor::streamEncodeMapPair enc "key1" "value1"
    cbor::streamEncodeMapPair enc "key2" [list 4 5 6]
    cbor::streamEncodeBreak enc
    
    # Another definite value
    cbor::streamEncodeValue enc 42
    
    cbor::streamEncoderClose enc
    close $fp
    
    # Verify
    set fp [open "encode_mixed.cbor" rb]
    fconfigure $fp -translation binary
    set dec [cbor::streamDecoderCreate $fp]
    
    set v1 [cbor::streamDecodeNext dec]
    set v2 [cbor::streamDecodeNext dec]
    set v3 [cbor::streamDecodeNext dec]
    
    if {[llength $v1] == 3 && [dict exists $v2 key1] && $v3 == 42} {
        puts "  ✓ Mixed definite/indefinite encoded correctly"
    } else {
        puts "  ✗ ERROR: mixed encoding mismatch"
    }
    
    cbor::streamDecoderClose dec
    close $fp
}

proc test_error_unclosed {} {
    puts "\nTest 7: Error on unclosed container"
    set fp [open "encode_error.cbor" wb]
    fconfigure $fp -translation binary
    
    set enc [cbor::streamEncoderCreate $fp]
    cbor::streamEncodeArrayStart enc -indefinite 1
    cbor::streamEncodeArrayItem enc 1
    # Deliberately don't close
    
    if {[catch {cbor::streamEncoderClose enc} err]} {
        if {[string match "*Unclosed containers*" $err]} {
            puts "  ✓ Correctly detected unclosed container"
        } else {
            puts "  ✗ ERROR: unexpected error: $err"
        }
    } else {
        puts "  ✗ ERROR: should have detected unclosed container"
    }
    
    close $fp
}

proc test_roundtrip {} {
    puts "\nTest 8: Full encode/decode roundtrip"
    set original [dict create \
        users [list \
            [dict create id 1 name "Alice" active true] \
            [dict create id 2 name "Bob" active false] \
        ] \
        count 2 \
        metadata [dict create version "1.0" timestamp 1234567890] \
    ]
    
    # Encode using streaming
    set fp [open "encode_roundtrip.cbor" wb]
    fconfigure $fp -translation binary
    set enc [cbor::streamEncoderCreate $fp]
    cbor::streamEncodeValue enc $original
    cbor::streamEncoderClose enc
    close $fp
    
    # Decode using streaming
    set fp [open "encode_roundtrip.cbor" rb]
    fconfigure $fp -translation binary
    set dec [cbor::streamDecoderCreate $fp]
    set decoded [cbor::streamDecodeNext dec]
    cbor::streamDecoderClose dec
    close $fp
    
    # Compare
    if {[dict get $decoded count] == 2 && [llength [dict get $decoded users]] == 2} {
        puts "  ✓ Full roundtrip successful"
    } else {
        puts "  ✗ ERROR: roundtrip data mismatch"
    }
}

# Run all tests
test_basic_values
test_indefinite_array
test_indefinite_map
test_nested_structures
test_large_stream
test_mixed_definite_indefinite
test_error_unclosed
test_roundtrip

puts "\n✓ All streaming encode tests completed!"
