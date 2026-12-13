# Build Two: The Relaunch

Build One's migration notes said the same thing three different ways:
decommission it once Build Two ships. Nobody ever did, and now Marisol
Fenn knows why -- whoever wrote Build Two never actually finished
replacing it. They rewrote the storefront, added a login, added
search, added an invoice page nobody asked for yet. What they didn't
do was go back and check whether the mistakes from the first version
were still possible to make twice.

They were. Marisol doesn't document that part of her findings this
time -- Palimpsest's own engineers insist Build One's bugs are "not
relevant anymore," and she'd rather they find out for themselves than
take her word for it.

What's new this time is worse: a login form that trusts whatever
string it's handed, and a search box that does the same. Between
them, they hand over a password that was never supposed to leave the
database -- and an invoice feature that, it turns out, will fetch a
file from anywhere on disk if you just ask it to.

Build Two was supposed to be the fix. Marisol's case file says
otherwise.
