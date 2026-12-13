{words from input run as code} //
1 acc#
{acc~ 1 - =~ acc#} 'sq' ><
{acc~ 2 * =~ acc#} 'dbl' ><
{acc~ 1 + =~ acc#} 'inc' ><
{acc~ >} 'show' ><
{line <_  eof~ 1 == <-?  line~  go.} go$
go.
acc~ >
