{Bindings are pairs in a stack. A child starts a new search range.
 Unwinding restores the previous range without touching its slots.} //
{ nextSlot~ slotLimit~ >>= invalid.? //
  nextSlot~ assigned# nextSlot; } fresh$
{ atBinding~ 1 + =~ slotIndex#
  bindings slotIndex~ mapped [l] mapped~ assigned# } foundBinding$
{ atBinding~ bindingBase~ == <-? //
  atBinding~ 2 - =~ atBinding#
  bindings atBinding~ spelling [l]
  spelling~ argument~ == foundBinding.? //
  spelling~ argument~ == <-? //
  searchBinding.. } searchBinding$

{ 0 assigned# bindingEnd~ atBinding# searchBinding. } resolve$
{ argument~ bindings bindingEnd~ l= bindingEnd;
  assigned~ bindings bindingEnd~ l= bindingEnd; } setBinding$
{ argument~ bindings l assigned~ bindings l bindingEnd~ 2 + =~ bindingEnd# } appendBinding$
{ bindings bindingSize #l
  bindingEnd~ bindingSize~ == appendBinding.? //
  bindingEnd~ bindingSize~ >> <-? //
  setBinding. } bind$
{ fresh. bind. } newLocal$
