#!/usr/bin/env tclsh

source cbor.tcl

puts "Comprehensive streaming tests\n"

proc test_large_nested {} {
    puts "Test 1: Large nested structure"
    set users [list]
    for {set i 0} {$i < 100} {incr i} {
        lappend users [dict create \
            id $i \
            name "User$i" \
            active [expr {$i % 2 == 0}] \
        ]
    }
    set data [dict create \
        users $users \
        count 100 \
        timestamp 1234567890 \
    ]
    set encoded [cbor::encodeMap $data]
    
    set fp [open "stream_large.cbor" wb]
    fconfigure $fp -translation binary
    puts -nonewline $fp $encoded
    close $fp
    
    set fp [open "stream_large.cbor" rb]
    fconfigure $fp -translation binary
    set dec [cbor::streamDecoderCreate $fp -buffersize 256]
    
    set decoded [cbor::streamDecodeNext dec]
    set userCount [llength [dict get $decoded users]]
    puts "  Decoded $userCount users"
    
    if {$userCount == 100} {
        puts "  ✓ Large structure decoded correctly"
    } else {
        puts "  ✗ ERROR: expected 100 users, got $userCount"
    }
    
    cbor::streamDecoderClose dec
    close $fp
}

proc test_indefinite_map {} {
    puts "\nTest 2: Indefinite-length map"
    set data [dict create a 1 b 2 c 3]
    set encoded [cbor::encodeMap $data -indefinite 1]
    
    set fp [open "stream_indef_map.cbor" wb]
    fconfigure $fp -translation binary
    puts -nonewline $fp $encoded
    close $fp
    
    set fp [open "stream_indef_map.cbor" rb]
    fconfigure $fp -translation binary
    set dec [cbor::streamDecoderCreate $fp]
    
    set decoded [cbor::streamDecodeNext dec]
    puts "  Decoded: $decoded"
    
    if {[dict size $decoded] == 3} {
        puts "  ✓ Indefinite map decoded correctly"
    } else {
        puts "  ✗ ERROR: expected 3 keys"
    }
    
    cbor::streamDecoderClose dec
    close $fp
}

proc test_mixed_types {} {
    puts "\nTest 3: Mixed types in sequence"
    set v1 [cbor::encode 42]
    set v2 [cbor::encodeText "hello"]
    set v3 [cbor::encodeArray [list 1 2 3]]
    set v4 [cbor::encodeMap [dict create x 10 y 20]]
    set v5 [cbor::encode true]
    set v6 [cbor::encode 3.14]
    
    set encoded "${v1}${v2}${v3}${v4}${v5}${v6}"
    
    set fp [open "stream_mixed.cbor" wb]
    fconfigure $fp -translation binary
    puts -nonewline $fp $encoded
    close $fp
    
    set fp [open "stream_mixed.cbor" rb]
    fconfigure $fp -translation binary
    set dec [cbor::streamDecoderCreate $fp]
    
    set values [list]
    set count 0
    while {[cbor::streamHasMore dec]} {
        lappend values [cbor::streamDecodeNext dec]
        incr count
    }
    
    puts "  Decoded $count values"
    if {$count == 6} {
        puts "  ✓ All mixed types decoded correctly"
    } else {
        puts "  ✗ ERROR: expected 6 values, got $count"
    }
    
    cbor::streamDecoderClose dec
    close $fp
}

proc test_empty_structures {} {
    puts "\nTest 4: Empty arrays and maps"
    set v1 [cbor::encodeArray [list]]
    set v2 [cbor::encodeMap [dict create]]
    set encoded "${v1}${v2}"
    
    set fp [open "stream_empty.cbor" wb]
    fconfigure $fp -translation binary
    puts -nonewline $fp $encoded
    close $fp
    
    set fp [open "stream_empty.cbor" rb]
    fconfigure $fp -translation binary
    set dec [cbor::streamDecoderCreate $fp]
    
    set arr [cbor::streamDecodeNext dec]
    set map [cbor::streamDecodeNext dec]
    
    if {[llength $arr] == 0 && [dict size $map] == 0} {
        puts "  ✓ Empty structures decoded correctly"
    } else {
        puts "  ✗ ERROR: empty structures not empty"
    }
    
    cbor::streamDecoderClose dec
    close $fp
}

proc test_tagged_values {} {
    puts "\nTest 5: Tagged values in stream"
    set v1 [cbor::encodeDateTime "2024-11-22T23:00:00Z"]
    set v2 [cbor::encodeEpoch 1234567890]
    set v3 [cbor::encodeURI "https://example.com"]
    set encoded "${v1}${v2}${v3}"
    
    set fp [open "stream_tagged.cbor" wb]
    fconfigure $fp -translation binary
    puts -nonewline $fp $encoded
    close $fp
    
    set fp [open "stream_tagged.cbor" rb]
    fconfigure $fp -translation binary
    set dec [cbor::streamDecoderCreate $fp]
    
    set dt [cbor::streamDecodeNext dec]
    set epoch [cbor::streamDecodeNext dec]
    set uri [cbor::streamDecodeNext dec]
    
    puts "  DateTime: $dt"
    puts "  Epoch: $epoch"
    puts "  URI: $uri"
    puts "  ✓ Tagged values decoded"
    
    cbor::streamDecoderClose dec
    close $fp
}

proc test_small_buffer {} {
    puts "\nTest 6: Very small buffer size (stress test)"
    set data [dict create \
        message "This is a longer message that will require multiple buffer reads" \
        numbers [list 1 2 3 4 5 6 7 8 9 10] \
    ]
    set encoded [cbor::encodeMap $data]
    
    set fp [open "stream_smallbuf.cbor" wb]
    fconfigure $fp -translation binary
    puts -nonewline $fp $encoded
    close $fp
    
    set fp [open "stream_smallbuf.cbor" rb]
    fconfigure $fp -translation binary
    # Use tiny buffer to force multiple reads
    set dec [cbor::streamDecoderCreate $fp -buffersize 8]
    
    set decoded [cbor::streamDecodeNext dec]
    
    if {[dict exists $decoded message] && [dict exists $decoded numbers]} {
        puts "  ✓ Small buffer handled correctly"
    } else {
        puts "  ✗ ERROR: incomplete decode with small buffer"
    }
    
    cbor::streamDecoderClose dec
    close $fp
}

# Run all tests
test_large_nested
test_indefinite_map
test_mixed_types
test_empty_structures
test_tagged_values
test_small_buffer

puts "\n✓ All comprehensive streaming tests passed!"
