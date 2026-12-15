# MicroGPT in pure Hew

A complete GPT language model, trained and sampled from scratch in Hew with no
FFI and no tensor library. It is a port of Karpathy's
[microgpt.py](https://gist.github.com/karpathy/8627fe009c40f57531cb18360106ce95):
a character-level transformer that reads 32,000 names and then invents new
ones.

## Running it

The program reads its dataset from `input.txt` in the current directory. Fetch
the same names list the Python version uses:

```bash
cd microgpt
curl -L -o input.txt https://raw.githubusercontent.com/karpathy/makemore/988aa59/names.txt
cd ..
```

Build from the repository root and run inside `microgpt/`:

```bash
make build/microgpt/microgpt
cd microgpt && ../build/microgpt/microgpt
```

Training takes about two seconds. Most of the time goes to building and
walking the autograd tape.

```
num docs: 32033
vocab size: 27
num params: 4192
step 1 / 200 | loss 3.36597
step 2 / 200 | loss 3.42427
...
step 200 / 200 | loss 2.59956
--- inference (new, hallucinated names) ---
sample  1: jamin
sample  2: antri
sample  3: jadin
sample  4: auma
sample  5: namada
...
```

## Profiling

To inspect an optimized run with source locations, build with debug
information. With [Samply](https://github.com/mstange/samply)
installed, run these commands from the `microgpt/` directory:

```bash
hew build -g --opt-level 2 microgpt.hew
samply record ./microgpt
```

The default build uses optimization level 0 and strips symbols. After rebuilding
with `-g`, make a new recording so Samply captures the updated executable.

## Matching the Python reference

`std.random` implements CPython's Mersenne Twister, `gauss`, `shuffle` and
weighted `choices`, so seed 42 gives the same document order, initial weights
and sampling draws as `microgpt.py`. Every operation is also defined as in the
Python `Value` class (`-a` is `a * -1`, `a / b` is `a * b ** -1`, a constant
operand becomes a leaf), so the floating-point arithmetic is the same.

Run `microgpt.py` with `num_steps = 200` and the results agree to the
precision Hew prints, six significant figures: all 200 training losses and all
20 sampled names are identical. The Python version adds gradients in a
different order during the backward pass, which can change the last bit of a
gradient but not the printed results.

## How it is built

- **`autograd.hew`** is a scalar reverse-mode autograd engine. Each operation
  appends a node to a `Tape`: its value and an `Op` enum naming its inputs
  (`Add(Value, Value)`, `Pow(Value, f64)`, `Relu(Value)` and so on). A node
  only refers to earlier nodes, so `backward` is one reverse sweep that matches
  on each `Op` to apply the chain rule. Vector and matrix operations (`dot`,
  `linear`, `softmax`, `rmsnorm`, the element-wise `add_each` and `relu_each`)
  are built from those primitives. Run it on its own to differentiate a small
  expression:

  ```bash
  make build/microgpt/autograd && build/microgpt/autograd
  ```

- **`microgpt.hew`** imports the engine with `import autograd.{Tape, Value};`
  and adds the model:
  - a `Tokenizer` that maps each character to a token id, plus a BOS token
    marking the start and end of a name; `decode` returns `None` for BOS, which
    is how sampling knows a name has ended;
  - a `Model` record holding the embeddings, the output head and a
    `Vec<Layer>`, where each `Layer` record holds one transformer block's
    weight matrices (`Vec<Vec<Value>>`, one row per output), as in
    microgpt.py's `state_dict`;
  - a `Context` for one forward pass: the tape plus a `KvCache` per block.
    `gpt` runs the blocks, `attention` and `head` compute multi-head causal
    attention over the cache, and `mlp` the feed-forward block, with RMSNorm
    and residual connections throughout;
  - `Adam` with bias correction, and a learning rate that decays linearly to
    zero;
  - `sample`, which draws names at temperature 0.5.

  Each training step starts a fresh tape whose first leaves are the current
  weights, in a fixed order, so the `Value` handles stored in `Model` stay valid
  from one step to the next.

## Tests

`tests/microgpt_test.hew` checks the tape's values and gradients against the
Python `Value` class on small graphs (softmax with cross-entropy, RMSNorm, a
two-layer MLP), the tokenizer, and one complete training step against
microgpt.py itself: the loss, gradients and Adam update for the name "emma"
from the seed-42 initial weights. It also checks that `std.math` and
`std.random` reproduce CPython's results bit for bit. None of the tests need
the dataset. From the repository root:

```bash
hew test tests/microgpt_test.hew
```
