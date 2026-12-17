std/money.s.
{0.10} moneyparse {0.20} moneyparse moneyadd moneyfmt >
{-0.05} moneyparse moneyfmt >
{1} moneyparse {0.1} moneyparse moneysub moneyfmt >
{12.30} moneyparse -3 moneytimes moneyfmt >
{9999999999999.99} moneyparse moneyfmt >
{-9999999999999.99} moneyparse moneyfmt >
{9999999999999.99} moneyparse 1 moneyadd >
{9999999999999.99} moneyparse 2 moneytimes >
{-9999999999999.99} moneyparse 1 moneysub >
{0.00} moneyparse moneyfmt >
{-.3} moneyparse >
{1.} moneyparse >
{1 2} moneyparse >
{12e3} moneyparse >
{--2} moneyparse >
{} moneyparse >
{12.345} moneyparse 23 moneyadd moneyfmt >
{10.00} moneyparse 1.5 moneytimes >
{bad} 10 moneyadd >
10 {bad} moneyadd >
sentinel 111 50 moneysub moneyfmt >
