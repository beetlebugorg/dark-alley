# What this shows: a small query language over the rows of the process table.
# APIs: Tcl core only: regexp, string match, scan, dict. No Tk, no clock, no file, no random.
# Platforms: each. The caller gives the rows and the name of the user.
# SPDX-License-Identifier: MIT

# The filter query (docs/dev/spec.md, sections 3.5 and 12, item 13).
#
# A query is a list of terms separated by white space. Each term must
# match. A term is one of:
#
#   word            a part of the name, the command line, or the user, any case
#   key:value       a field: user:me, user:root, state:R, unit:NAME,
#                   cgroup:PART, container:ID, name:PART, pid:N
#   key>number      a comparison with >, >=, <, <=, =, or !=: cpu>5,
#                   mem>100M, threads>=8, nice<0, pid=1, gpu>10
#   gpu             the process uses a GPU
#   -term           the term does not match
#
# A size can end in the binary suffixes K, M, G, and T: mem>100M is more than
# 104,857,600 bytes. Quotes group text with spaces: name:"web server".
#
# A row is a dict with the keys pid, name, user, state, cpu (percent), mem
# (bytes), threads, nice, gpu (percent or empty), cmd, unit, cgroup, and
# container. A key that a row does not have matches no term of that key.

namespace eval da::filter {
    # The text keys and the number keys of a term.
    variable text_keys {name user state unit cgroup container cmd}
    variable number_keys {pid cpu mem threads nice gpu ppid}
    variable sizes {K 1024 M 1048576 G 1073741824 T 1099511627776}

    namespace export parse matches select
}

# da::filter::parse query
#
# Returns a parsed query: a list of clauses. A bad key or a bad number is
# an error with the code {DA FILTER}.
proc da::filter::parse {query} {
    set clauses {}
    foreach token [Tokenize $query] {
        lappend clauses [Clause $token]
    }
    return $clauses
}

# da::filter::matches row query ?me?
#
# True when the row matches each clause. QUERY is a parsed query. ME is
# the name of the user, for user:me.
proc da::filter::matches {row query {me ""}} {
    foreach clause $query {
        lassign $clause neg kind key op value
        set ok [Match $row $kind $key $op $value $me]
        if {$neg} { set ok [expr {!$ok}] }
        if {!$ok} { return 0 }
    }
    return 1
}

# da::filter::select rows query ?me?
#
# Returns the rows that match a query text or a parsed query, in order.
proc da::filter::select {rows query {me ""}} {
    if {[string trim $query] eq ""} { return $rows }
    if {![IsParsed $query]} { set query [parse $query] }
    set out {}
    foreach row $rows {
        if {[matches $row $query $me]} { lappend out $row }
    }
    return $out
}

# True for a parsed query: a list of clauses of five words.
proc da::filter::IsParsed {query} {
    if {[catch {llength $query} n] || $n == 0} { return 0 }
    foreach c $query {
        if {[catch {llength $c} k] || $k != 5 || [lindex $c 1] ni {word text number flag}} {
            return 0
        }
    }
    return 1
}

# Splits a query into terms. Quotes group text with spaces.
proc da::filter::Tokenize {query} {
    set out {}
    set cur ""
    set quoted 0
    set any 0
    foreach ch [split $query ""] {
        if {$ch eq "\""} {
            set quoted [expr {!$quoted}]
            set any 1
        } elseif {!$quoted && [string is space $ch]} {
            if {$any} { lappend out $cur }
            set cur ""
            set any 0
        } else {
            append cur $ch
            set any 1
        }
    }
    if {$quoted} {
        return -code error -errorcode {DA FILTER} "a quote has no end"
    }
    if {$any} { lappend out $cur }
    return $out
}

# A clause: {neg kind key op value}.
proc da::filter::Clause {token} {
    variable text_keys
    variable number_keys
    set neg 0
    if {[string index $token 0] eq "-" && [string length $token] > 1} {
        set neg 1
        set token [string range $token 1 end]
    }
    if {[regexp {^([a-z_]+)(>=|<=|!=|>|<|=)(.*)$} $token -> key op value]} {
        if {$key ni $number_keys && $key ni $text_keys} {
            return -code error -errorcode {DA FILTER} "unknown key \"$key\": use [join [concat $text_keys $number_keys] {, }]"
        }
        if {$key ni $number_keys} {
            return -code error -errorcode {DA FILTER} "\"$key\" has no comparison: use $key:TEXT"
        }
        return [list $neg number $key $op [Number $key $value]]
    }
    if {[regexp {^([a-z_]+):(.*)$} $token -> key value]} {
        if {$key in $number_keys} {
            return [list $neg number $key = [Number $key $value]]
        }
        if {$key ni $text_keys} {
            return -code error -errorcode {DA FILTER} "unknown key \"$key\": use one of [join [concat $text_keys $number_keys] {, }]"
        }
        return [list $neg text $key : $value]
    }
    if {$token eq "gpu"} {
        return [list $neg flag gpu "" ""]
    }
    return [list $neg word "" "" $token]
}

# A number of a term, with the binary suffixes for mem.
proc da::filter::Number {key value} {
    variable sizes
    set v [string trim $value]
    if {[regexp {^(-?[0-9]+(?:\.[0-9]+)?)([KMGTkmgt])?(?:i?[Bb])?$} $v -> n suffix]} {
        if {$suffix ne ""} {
            return [expr {$n * [dict get $sizes [string toupper $suffix]]}]
        }
        return $n
    }
    return -code error -errorcode {DA FILTER} "\"$value\" is not a number for $key"
}

# True when one clause matches a row.
proc da::filter::Match {row kind key op value me} {
    switch -- $kind {
        word {
            foreach k {name cmd user} {
                if {[dict exists $row $k] && [string first [string tolower $value] [string tolower [dict get $row $k]]] >= 0} {
                    return 1
                }
            }
            return 0
        }
        flag {
            return [expr {[dict exists $row gpu] && [dict get $row gpu] ne ""}]
        }
        text {
            if {![dict exists $row $key]} { return 0 }
            set have [dict get $row $key]
            switch -- $key {
                user {
                    if {$value eq "me"} { set value $me }
                    return [expr {[string equal -nocase $have $value]}]
                }
                state {
                    return [expr {[string equal -nocase [string index $have 0] [string index $value 0]] || [string equal -nocase $have $value]}]
                }
                default {
                    return [expr {[string first [string tolower $value] [string tolower $have]] >= 0}]
                }
            }
        }
        number {
            if {![dict exists $row $key]} { return 0 }
            set have [dict get $row $key]
            if {![string is double -strict $have]} { return 0 }
            switch -- $op {
                >  { return [expr {$have > $value}] }
                >= { return [expr {$have >= $value}] }
                <  { return [expr {$have < $value}] }
                <= { return [expr {$have <= $value}] }
                =  { return [expr {$have == $value}] }
                != { return [expr {$have != $value}] }
            }
        }
    }
    return 0
}
