{Generate one value per argument. Double each index, add one, then
 shift the result down by three. Both maps share one counted loop.} //
{n~ xs l} fill$ argc~ fill &&&
⟪xs…⟫ 2 * =~ 1 + =~ ⨝ odds into
⟪odds…⟫ 3 - =~ ⨝ shifted into
shifted line l/ {~line~} >
