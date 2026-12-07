;; Python snippets, ported from
;; ~/dotfiles/nvim/LuaSnip/python/{python,numpy,docs,mpl,torch,praktikum}.lua

(require "cogs/autosnippets.scm")

(define PY "python")

;; --- python.lua ---------------------------------------------------------------

(snip! PY "main" "if __name__ == \"__main__\":\n    <VISUAL>" 'line-begin)
(snip! PY "class" "class $0(<++>):\n    def __init__(self<++>):\n        <++>" 'manual 'line-begin)
(snip! PY "XX" "sys.exit()" 'line-begin)
;; function def with docstring (the original uses a choice node; the
;; docstring variant is the first choice)
(snip! PY "ff" "def $0(<++>):\n    \"\"\"\n    <++>\n    \"\"\"\n    <VISUAL+>" 'line-begin)
(snip! PY "__" "def __init__(self$0):\n    <VISUAL+>" 'line-begin)
(snip! PY "time" "start = time.time()\n<VISUAL>\nend = time.time()" 'manual)
(snip! PY "iff" "if $0:\n    <VISUAL+>")
(snip! PY ";r" "return" 'line-begin)
(snip! PY ";s" "self.")
(snip! PY ";S" "self")
(snip! PY "impn" "import numpy as np")
(snip! PY "impm" "import matplotlib.pyplot as plt")
(snip! PY "imps" "import scipy as sc")
(snip! PY "impp" "import scienceplots  # noqa: F401")

;; --- numpy.lua ------------------------------------------------------------------

(snip! PY "nlt" "np.loadtxt(<VISUAL>)")
(snip! PY "nlp" "np.linspace(<VISUAL>)")
(snip! PY "nzl" "np.zeros_like(<VISUAL>)")
(snip! PY "npz" "np.zeros(<VISUAL>)")

;; --- docs.lua --------------------------------------------------------------------

(snip! PY "PP" "Parameters\n----------\n$0 : <++>\n    <VISUAL+>" 'line-begin)
(snip! PY "RR" "Returns\n----------\n$0 : <++>\n    <VISUAL+>" 'line-begin)
(snip! PY "::" "$0 : <++>\n    <VISUAL+>" 'line-begin)
(snip! PY "--" "# -------------------------------------------------------------------- #" 'line-begin)
(snip! PY "cc" "\"\"\"\n<VISUAL>\n\"\"\"" 'line-begin)

;; --- mpl.lua ---------------------------------------------------------------------

(snip! PY "fx" "fig, ax = plt.subplots(<VISUAL>)" 'line-begin)
(snip! PY "pltsh" "plt.show()<VISUAL>" 'line-begin)
(snip! PY "pltsv" "plt.savefig(\"<VISUAL>.pdf\", bbox_inches='tight')" 'line-begin)
(snip! PY "plthi" "plt.hist(<VISUAL>)" 'line-begin)
(snip! PY "pltp" "plt.plot(<VISUAL>)" 'line-begin)
(snip! PY "xp" "ax.plot(<VISUAL>)" 'line-begin)
(snip! PY "xxl" "ax.set_xlabel(<VISUAL>)" 'line-begin)
(snip! PY "xyl" "ax.set_ylabel(<VISUAL>)" 'line-begin)
(snip! PY "xt" "ax.set_title(<VISUAL>)" 'line-begin)
(snip! PY "ttl" "plt.tight_layout()" 'line-begin)
(snip! PY "stem" "(markers, stemlines, baseline) = ax.stem($0)\nplt.setp(markers, marker='o', markerfacecolor=<++>, markeredgecolor=\"none\", markersize=6)\nplt.setp(baseline, color=<++>, linestyle=\"-\")\nplt.setp(stemlines, linestyle=\"--\", color=<++>, linewidth=2)" 'line-begin)
(snip! PY "spines" "def remove_spines(ax):\n    ax.spines['top'].set_visible(False)\n    ax.spines['right'].set_visible(False)\n    ax.get_xaxis().tick_bottom()\n    ax.get_yaxis().tick_left()" 'manual 'line-begin)

;; --- torch.lua (all manual) --------------------------------------------------------

(snip! PY "itorch" "import torch\nfrom torch import nn\nfrom torch.utils.data import Dataset, DataLoader" 'manual 'line-begin)
(snip! PY "model" "class FooNet(nn.Module):\n    def __init__(self):\n        super(FooNet, self).__init__()\n        $0\n\n    def forward(self, x):\n        <++>" 'manual 'line-begin)
(snip! PY "dataset" "class FooDataset(Dataset):\n    def __init__(self, ...):\n        $0\n\n    def __getitem__(self, index):\n        # Returns the (feature vector, label) tuple at index `index`\n        <++>\n\n    def __len__(self):\n        # Return number of instances in dataset\n        <++>" 'manual 'line-begin)
(snip! PY "optim" "optim = torch.optim.SGD(model.parameters(), lr=$0)" 'manual 'line-begin)
(snip! PY "train" "def train_loop(dataloader, model, loss_fn, optim):\n    N = len(dataloader.dataset)\n\n    # Loop over all minibatches in dataset\n    for mb, (X, y) in enumerate(dataloader):\n        # Compute prediction and loss\n        pred = model(X)\n        loss = loss_fn(pred, y)\n\n        # Backpropagation\n        optimizer.zero_grad()\n        loss.backward()\n        optimizer.step()\n\n        # Log loss and number of instances trained\n        if mb % $0 == 0:\n            loss, n = loss.item(), mb * len(X)\n            print(\"loss: {:.7f}  [{:5d}/{:5d}]\".format(loss, n, N))" 'manual 'line-begin)
(snip! PY "test" "def test_loop(dataloader, model, loss_fn):\n    N = len(dataloader.dataset)\n    num_batches = len(dataloader)\n    test_loss = 0\n    correct_preds = 0\n\n    with torch.no_grad():\n        for X, y in dataloader:\n            pred = model(X)\n            test_loss += loss_fn(pred, y).item()\n            correct_preds += (pred.argmax(1) == y).type(torch.float).sum().item()\n\n    test_loss /= num_batches\n    print(\"Test Error: \\n  Accuracy: {:.1f}%\\n  Avg loss per minibatch: {:8f} \\n\".format((100*correct_preds/N), test_loss))" 'manual 'line-begin)

;; --- praktikum.lua -------------------------------------------------------------------

(snip! PY "1pp" "#== 1P ==" 'line-begin)
(snip! PY "2pp" "#== 2P ==" 'line-begin)
(snip! PY "3pp" "#== 3P ==" 'line-begin)
(snip! PY "4pp" "#== 4P ==" 'line-begin)
(snip! PY "5pp" "#== 5P ==" 'line-begin)
(snip! PY "6pp" "#== 6P ==" 'line-begin)
(snip! PY "7pp" "#== 7P ==" 'line-begin)
(snip! PY "8pp" "#== 8P ==" 'line-begin)
(snip! PY "9pp" "#== 9P ==" 'line-begin)
