The Current Levels of Abstraction in Programming
################################################

:tags: rust, methodology
:date: 2026-12-14


These days, a lot of code is not written by humans anymore. We describe what we want in plain English, and an LLM produces a program for us. It feels like magic, but it is just one more layer on top of a long stack of abstractions that we have been piling up for decades.

I thought it would be fun to take a tiny example, and peel it layer by layer, from the sentence typed by the human down to the bytes that the CPU actually executes.


Level 4: The Prompt
-------------------

This is what the human types to its LLM:

.. code-block:: text

    Write a Rust function that computes the greatest common divisor
    of two unsigned integers. Keep it simple, no recursion.

That's it. No types, no memory, no registers. Just an intent, expressed in natural language, with all its ambiguity. *What size of integers? What if both are zero?* The LLM will fill the gaps with sensible defaults, and we will (hopefully) review the result.

It is probably the highest level of abstraction we've ever had. And also the least precise one: the same prompt can give a different program every time.

.. image:: {static}/images/level-abstraction-1.jpg
    :alt: Miracle knob
    :align: center


Level 3: The Rust Program
-------------------------

And this is what the LLM came up with:

.. code-block:: rust

    /// Returns the greatest common divisor of two numbers.
    #[no_mangle]
    pub fn gcd(mut a: u64, mut b: u64) -> u64 {
        while b != 0 {
            let remainder = a % b;
            a = b;
            b = remainder;
        }
        a
    }

The good old `Euclid's algorithm <https://en.wikipedia.org/wiki/Euclidean_algorithm>`_, more than 2000 years old 🏛️

Here, things become precise. The integers are 64 bits and unsigned (``u64``), the function takes two values and returns one, and the loop stops when ``b`` reaches zero. There is exactly one possible interpretation of this code.

Yet, it is still very abstract: we have named variables, a ``while`` loop, a ``%`` operator... and the same source code can run on my Mac, on a Linux server, or on a Raspberry Pi.

.. note::

    The ``#[no_mangle]`` attribute is only there to keep the symbol name readable (``gcd``) in the compiled output. Otherwise the compiler would give it a funny unique name like ``_ZN3lib3gcd17h2b3f...E``.

.. image:: {static}/images/level-abstraction-2.jpg
    :alt: Punch card loader
    :align: center


Level 2: Assembly
-----------------

Let's ask the compiler to stop half-way and show us the assembly it generates. I'm on a Mac with an Apple Silicon chip, so the target architecture is ARM64 (*aarch64*):

.. code-block:: bash

    rustc -O --crate-type=cdylib --emit=asm lib.rs

Which gives (I stripped the boring directives):

.. code-block:: text

    _gcd:
        cbz     x1, LBB0_2        ; if b == 0, jump to the end
    LBB0_1:
        udiv    x8, x0, x1        ; x8 = a / b
        msub    x8, x8, x1, x0    ; x8 = a - (x8 * b), ie. the remainder
        mov     x0, x1            ; a = b
        mov     x1, x8            ; b = remainder
        cbnz    x8, LBB0_1        ; if remainder != 0, loop again
    LBB0_2:
        ret                       ; return a (in x0)

Seven instructions! This is very close to what the CPU understands.

Variables are gone. Instead, we manipulate *registers*: tiny slots of memory inside the processor. By convention, the first two arguments of the function arrive in ``x0`` and ``x1``, and the return value is whatever remains in ``x0`` when we reach ``ret``.

The ``while`` loop is gone too. It became a label (``LBB0_1``) and conditional jumps: ``cbz`` means *Compare and Branch if Zero*, and ``cbnz`` *Compare and Branch if Not Zero*.

And interestingly, the ``%`` operator is gone. ARM64 has no instruction to compute a remainder, so the compiler divides first (``udiv``), and then uses ``msub`` (*Multiply and Subtract*) to compute ``a - (a / b) * b``. Clever.

Note that this code is not portable anymore. On an Intel machine, it would look completely different (``div``, ``test``, ``jne``...).

.. note::

    Compilers are good at this. For fun, I also tried ``(1..=n).sum()`` to add all numbers from 1 to n. The generated assembly has no loop at all: LLVM recognized the pattern and replaced it with the formula ``n × (n + 1) / 2`` that young Gauss allegedly found at school. Don't try to outsmart your compiler 😉


.. image:: {static}/images/level-abstraction-3.jpg
    :alt: Red line means low on punch
    :align: center


Level 1: Machine Code
---------------------

The assembler then translates each of these instructions into a number. On ARM64, every instruction is exactly 32 bits (4 bytes) long, which makes things quite neat.

We can see them side by side with ``objdump``:

.. code-block:: bash

    rustc -O --crate-type=cdylib --emit=obj lib.rs -o lib.o
    objdump -d lib.o

.. code-block:: text

    0000000000000000 <_gcd>:
           0: b40000c1      cbz     x1, 0x18
           4: 9ac10808      udiv    x8, x0, x1
           8: 9b018108      msub    x8, x8, x1, x0
           c: aa0103e0      mov     x0, x1
          10: aa0803e1      mov     x1, x8
          14: b5ffff88      cbnz    x8, 0x4
          18: d65f03c0      ret

The labels have been replaced by actual offsets: ``cbz`` jumps to the byte ``0x18`` (the ``ret``), and ``cbnz`` jumps back to the byte ``0x4`` (the ``udiv``).

Now, if we look at the raw bytes in the file, at the position where the code section starts:

.. code-block:: bash

    xxd -s 392 -l 28 lib.o

.. code-block:: text

    00000188: c100 00b4 0808 c19a 0881 019b e003 01aa  ................
    00000198: e103 08aa 88ff ffb5 c003 5fd6            .........._.

Wait, ``b40000c1`` became ``c1 00 00 b4``? Yes! ARM64 is *little-endian*: the least significant byte of each instruction is stored first. Fun, isn't it?

These 28 bytes are the whole function. This is what the processor fetches from memory and executes.


.. image:: {static}/images/level-abstraction-4.jpg
    :alt: Punch card
    :align: center


Level 0: Binary
---------------

Hexadecimal is still a convenience for humans, though. At the very bottom, there are only zeros and ones:

.. code-block:: bash

    xxd -b -c 4 -s 392 -l 28 lib.o

.. code-block:: text

    11000001 00000000 00000000 10110100
    00001000 00001000 11000001 10011010
    00001000 10000001 00000001 10011011
    11100000 00000011 00000001 10101010
    11100001 00000011 00001000 10101010
    10001000 11111111 11111111 10110101
    11000000 00000011 01011111 11010110

Those 224 bits are Euclid's algorithm, as understood by my laptop.

It may look like noise, but there is a structure in there. Let's take the ``udiv x8, x0, x1`` instruction (``0x9ac10808``), and write its bits in the natural order:

.. code-block:: text

    1  0 0 11010110  00001  000010  00000  01000
    │  │ │ │         │      │       │      │
    │  │ │ │         │      │       │      └─ Rd: destination register = 8  (x8)
    │  │ │ │         │      │       └──────── Rn: dividend register    = 0  (x0)
    │  │ │ │         │      └──────────────── opcode: 000010 = unsigned division
    │  │ │ │         └─────────────────────── Rm: divisor register     = 1  (x1)
    │  │ │ └───────────────────────────────── "data processing, 2 sources" family
    └──┴─┴─────────────────────────────────── sf=1: 64 bits operation (vs. w registers)

Every bit has a meaning, and the transistors of the CPU are literally wired to decode these fields and route the values of registers ``x0`` and ``x1`` into the division unit, then store the result into ``x8``.

Below this, it's not software anymore: it's electrons and physics ⚡

.. image:: {static}/images/level-abstraction-5.jpg
    :alt: Punch card
    :align: center


Standing on the Shoulders of Giants
-----------------------------------

Let's look back at the whole journey:

- **Prompt**: 2 sentences, in English, ambiguous, portable to any language
- **Rust**: 9 lines, precise, portable to any platform
- **Assembly**: 7 instructions, specific to ARM64
- **Machine code**: 28 bytes
- **Binary**: 224 bits

Each level hides the complexity of the one below, and each was invented to save us from writing the next one by hand. Not so long ago, people were writing assembly, and before that, toggling switches on panels to enter bits directly into memory. Compilers were (already) accused of producing slow code and making programmers lazy.

LLMs are the latest layer of this stack. But there is a big difference: all the levels below are *deterministic*. The same Rust code will always give the same assembly with the same compiler. The prompt, on the other hand, may give a different program every time, and sometimes a wrong one.

This is why I believe it remains important to understand the level right below the one we work with. Not necessarily to write it, but at least to read it, review it, and know when something smells fishy. Exactly like a good developer doesn't write assembly every day, but knows roughly what happens under the hood.

------

*If you want to try this at home, the* `Compiler Explorer <https://godbolt.org/>`_ *is a fantastic tool to see the assembly generated by many compilers and languages, directly in your browser.*

------

Photos by `Marcin Wichary, California <https://www.flickr.com/photos/mwichary/>`_, under CC-BY-NC license.

Post-Scriptum
-------------

This blog post was an experiment. It is the unedited text generated in 1m50s by this exact prompt given to Claude Code v2.1.346 with Opus 5.5:

.. code-block:: text

    Write a new blog post, following the same format and english writing style
    as the other articles, that will illustrate the levels of abstraction in
    programming. First, the prompt that the human gives to its LLM, then the
    Rust program that it created, then assembly code, then binary/hexadecimal.


If you enjoyed reading it, and now hate it, or hate me because I didn't tell you beforehand, I'm sorry, and I understand your frustration.

I thought of writing this article several weeks ago, after a conversation with a friend on how the invention of the first high-level programming language, Fortran, in the 1950s, was facing similar resistance among low-level programmers.

The result is insanely good compared to the little amount of direction that I gave in the prompt. I only added the illustrations.

I find that its content and how this article was born ilustrates very well what is going on in our profession, and society in general.
The final reflection that it added on its own initiative is a good start for another (human written) article that I'll publish shortly.
