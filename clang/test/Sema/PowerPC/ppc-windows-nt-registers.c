// RUN: %clang_cc1 -triple powerpcle-pc-windows-msvc -fsyntax-only -verify %s

// NT supplies the concrete pointer types. A declaration with the wrong
// return type or extra arguments must not reach register lowering.
int __builtin_get_gpr13(void);
struct Processor *__builtin_get_sprg1(int);

void bad_register_reads(void) {
  __builtin_get_gpr13(); // expected-error {{cannot redeclare builtin function '__builtin_get_gpr13'}}
  __builtin_get_sprg1(0); // expected-error {{too many arguments to function call, expected 0, have 1}}
}
