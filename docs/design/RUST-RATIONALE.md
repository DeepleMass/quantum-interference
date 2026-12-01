# Rationale: Why the simulator core is written in Rust

This document records the design decision behind Phase 1's implementation language: a Rust core with Python bindings (pyo3), instead of pure Python, C++, or Julia. It is a trade-off argument, not a verdict — every alternative listed here would have worked, and the weakest point of the choice is named as openly as the strongest.

## The decision

`qsim` is a state-vector simulator: a vector of 2^n complex amplitudes, transformed by unitary matrices, measured with seeded statistics. The core is numerically intense and correctness-critical; the surrounding course material, cross-validation, and plotting belong in Python. The chosen split is a Rust core behind pyo3 bindings, with NumPy-array views passed across the boundary without copying.

## What Rust actually eliminates — and what it does not

The primary argument for Rust is compile-time elimination of an entire error class: memory-safety violations, double frees, use-after-free, and data races cannot be written in safe Rust. The ownership model additionally enforces a discipline the simulator needs anyway: there is exactly one state vector, and exactly one owner of it, at every point in time. Aliasing mistakes are compile errors, not measurement artifacts.

This claim has an honest limit. Not all runtime errors disappear at compile time: index out of bounds panics at runtime, an unwisely chosen `unwrap` crashes in operation. And the errors that matter most in this project — a wrong bit ordering, an almost-but-not-quite unitary transformation, a QFT with swapped endianness — are logic errors. No type signature catches them. Rust moves the memory-error class forward; no other.

## Arguments for the choice

Performance without a garbage collector. The simulator is contiguous numeric arrays over tight loops. There, GC pauses and unpredictable allocation cost real time; Rust has neither. Benchmark-relevant behavior is as predictable as C.

Zero-cost abstraction. Gates can be modeled as traits; monomorphization still yields flat, inline-friendly code. A generic framework pays no runtime tax.

Mature Python boundary. pyo3 is a well-trodden path, including zero-copy NumPy views — which is exactly what the specification's cross-validation against Qiskit requires.

Errors with names. `Result` and `Option` force the author to name, at write time, every failure that can occur; the signature carries the error semantics.

Ownership fits the domain. Whoever moves a state vector through an ownership model is forced to think explicitly about who possesses the quantum state and when — a didactic side effect that serves the subject rather than distracting from it.

## Arguments against the choice

The learning curve is the heaviest objection, and it is serious: this project's learning curve is quantum computing, not systems programming. The borrow checker and lifetimes can bind exactly the cognitive capacity that ought to go into Fourier transforms and interference. Slow compile cycles break the experimental flow precisely when one wants to try twenty variants of a measurement procedure.

Julia is the honest competitor: near-C speed on complex arrays, built for numerical work, interactive, and it would dissolve the Python boundary entirely. Pure NumPy would be the lowest didactic barrier and is fast enough for roughly 20–24 qubits — but neither offers a compile step that demands memory discipline. C++ is equally fast and would invert the core argument: it produces at runtime the memory errors Rust eliminates at compile time.

## Conclusion

Rust is a defensible choice here, not the only sensible one. It pays off most where speed at 24+ qubits counts and where ownership semantics match the structure of the state vector; it costs most if the learner does not yet know the language. The decision is therefore recorded as a trade-off: Rust over C++ for compile-time memory safety, Rust over Python and Julia for ownership fit and GC-free predictability, with the steeper entry threshold and the didactic side effect of forced thinking about possession both named as part of the bargain.
