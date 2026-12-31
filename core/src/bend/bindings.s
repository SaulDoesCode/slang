{Bindings are pairs in a stack. A child starts a new search range.
 Unwinding restores the previous range without touching its slots.} //
{ nextSlot~ slotLimit~ ge invalid.? //
  nextSlot~ assigned# nextSlot; } fresh$
{ atBinding~ inc slotIndex#
  bindings slotIndex~ mapped [l] mapped~ assigned# } foundBinding$
{ atBinding~ bindingBase~ eq <-? //
  atBinding~ 2 sub atBinding#
  bindings atBinding~ spelling [l]
  spelling~ argument~ eq foundBinding.? //
  spelling~ argument~ eq <-? //
  searchBinding.. } searchBinding$

{ 0 assigned# bindingEnd~ atBinding# searchBinding. } resolve$
{ argument~ bindings bindingEnd~ l= bindingEnd;
  assigned~ bindings bindingEnd~ l= bindingEnd; } setBinding$
{ argument~ bindings l assigned~ bindings l bindingEnd~ 2 add bindingEnd# } appendBinding$
{ bindings bindingSize #l
  bindingEnd~ bindingSize~ eq appendBinding.? //
  bindingEnd~ bindingSize~ gt <-? //
  setBinding. } bind$
{ fresh. bind. } newLocal$
