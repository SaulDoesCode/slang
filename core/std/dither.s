{Ordered dithering on an eight by eight tile. Each pair of coordinate
 bits picks a quadrant. The lowest bits contribute the highest weight.} //
std/core.s.

{2 frame :vertical@ :horizontal@
    :horizontal~ :vertical~ add 2 mod 2 mul :vertical~ add
 endframe} 'bayer.quadrant' ><

{2 frame :y@ :x@
    :x~ 2 mod :y~ 2 mod bayer.quadrant :coarse#
    :x~ 4 mod 2 ge {1} {0} if :middleX#
    :y~ 4 mod 2 ge {1} {0} if :middleY#
    :middleX~ :middleY~ bayer.quadrant :middle#
    :x~ 8 mod 4 ge {1} {0} if :fineX#
    :y~ 8 mod 4 ge {1} {0} if :fineY#
    :fineX~ :fineY~ bayer.quadrant :fine#
    :coarse~ 4 mul :middle~ add 4 mul :fine~ add
 endframe} 'bayer8' ><                   {x y → rank from 0 through 63} //

{Compare the remainder with the center of each rank interval.
 Cross multiplication keeps the entire calculation integral.} //
{3 frame :spacing@ :rank@ :value@
    :value~ dup 0 lt {drop 0} {} if
            dup 255 gt {drop 255} {} if :byte#
    :spacing~ dup 1 lt {drop 1} {} if :positive#
    :positive~ 255 :positive~ mod 0 gt {drop 1} {} if :step#
    :byte~ :step~ mod :remainder#
    :byte~ :remainder~ sub :lower#
    :rank~ 2 mul inc :step~ mul :threshold#
    :remainder~ 128 mul :threshold~ ge {1} {0} if :rise#
    :lower~ :rise~ :step~ mul add
 endframe} 'dither.channel' ><           {value rank spacing → display byte} //

{4 frame :spacing@ :y@ :x@ :value@
    :x~ :y~ bayer8 :rank#
    :value~ :rank~ :spacing~ dither.channel
 endframe} 'dither8' ><                  {value x y spacing → display byte} //

{Use one rank for all three channels to preserve neutral grays.} //
{6 frame :spacing@ :y@ :x@ :blue@ :green@ :red@
    :x~ :y~ bayer8 :rank#
    :red~   :rank~ :spacing~ dither.channel :outRed#
    :green~ :rank~ :spacing~ dither.channel :outGreen#
    :blue~  :rank~ :spacing~ dither.channel :outBlue#
    :outRed~ :outGreen~ :outBlue~
 endframe} 'ditherrgb' ><                {r g b x y spacing → r g b} //
