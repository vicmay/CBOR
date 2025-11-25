#!/usr/bin/env tclsh

source cbor.tcl

puts "Streaming decode tests\n"

proc test_basic_stream {} {
    puts "Test 1: basic definite value from file"
    set data [dict create name "Alice" age 30 active true]
    set encoded [cbor::encodeMap $data]

    set fp [open "stream_basic.cbor" wb]
    fconfigure $fp -translation binary
    puts -nonewline $fp $encoded
    close $fp

    set fp [open "stream_basic.cbor" rb]
    fconfigure $fp -translation binary

    set dec [cbor::streamDecoderCreate $fp]
    set value [cbor::streamDecodeNext dec]
    puts "  Decoded: $value"

    if {[cbor::streamHasMore dec]} {
        puts "  ERROR: streamHasMore returned 1 after full decode"
    } else {
        puts "  OK: no more data"
    }

    cbor::streamDecoderClose dec
    close $fp
}

proc test_indef_array {} {
    puts "Test 2: indefinite-length array from file"
    set encoded [cbor::encodeArray [list 1 2 3 4 5] -indefinite 1]

    set fp [open "stream_array.cbor" wb]
    fconfigure $fp -translation binary
    puts -nonewline $fp $encoded
    close $fp

    set fp [open "stream_array.cbor" rb]
    fconfigure $fp -translation binary

    set dec [cbor::streamDecoderCreate $fp]
    set value [cbor::streamDecodeNext dec]
    puts "  Decoded: $value"

    cbor::streamDecoderClose dec
    close $fp
}

proc test_multiple_values {} {
    puts "Test 3: multiple top-level values in one stream"
    set v1 [cbor::encode 1]
    set v2 [cbor::encode 2]
    set v3 [cbor::encode 3]
    set encoded "${v1}${v2}${v3}"

    set fp [open "stream_multi.cbor" wb]
    fconfigure $fp -translation binary
    puts -nonewline $fp $encoded
    close $fp

    set fp [open "stream_multi.cbor" rb]
    fconfigure $fp -translation binary

    set dec [cbor::streamDecoderCreate $fp]
    set vals [list]
    while {[cbor::streamHasMore dec]} {
        lappend vals [cbor::streamDecodeNext dec]
    }
    puts "  Decoded values: $vals"

    cbor::streamDecoderClose dec
    close $fp
}

proc test_incomplete {} {
    puts "Test 4: incomplete data should error"
    set data [cbor::encodeMap [dict create a 1 b 2]]
    # Truncate last byte
    set truncated [string range $data 0 end-1]

    set fp [open "stream_incomplete.cbor" wb]
    fconfigure $fp -translation binary
    puts -nonewline $fp $truncated
    close $fp

    set fp [open "stream_incomplete.cbor" rb]
    fconfigure $fp -translation binary
    set dec [cbor::streamDecoderCreate $fp]

    if {[catch {cbor::streamDecodeNext dec} err]} {
        if {[string match {*Incomplete CBOR data at end of stream*} $err]} {
            puts "  Got expected incomplete-data error"
        } else {
            puts "  ERROR: unexpected error: $err"
        }
    } else {
        puts "  ERROR: expected error on incomplete data"
    }

    cbor::streamDecoderClose dec
    close $fp
}

# Run tests
test_basic_stream
puts ""
test_indef_array
puts ""
test_multiple_values
puts ""
test_incomplete

puts "\nStreaming tests completed"
