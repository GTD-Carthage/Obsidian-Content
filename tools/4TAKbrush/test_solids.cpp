// Standalone: cl /std:c++17 /EHsc test_solids.cpp
#include "../../source/4TAK_solids.h"
#include <cassert>

using namespace Tak4::Solids;

Brush Box(Point lo, Point hi)
{
    Brush b;
    for (int k=0;k<3;++k)
    {
        Point n{};
        n[k]=1;
        b.sides.push_back({n,hi[k]});
        n[k]=-1;
        b.sides.push_back({n,-lo[k]});
    }
    assert(b.Build());
    return b;
}

void Check(std::vector<Brush> input,double expected)
{
    auto output=Partition(input);
    Pairs(output,[&](size_t i,size_t j){assert(!Subtract(output[i],output[j],nullptr));});
    double volume=0;
    for (auto &b:output) volume+=b.Size();
    assert(std::abs(volume-expected)<eps);
}

int main()
{
    auto a=Box({0,0,0},{10,10,10});
    Check({a,a},1000);
    Check({a,Box({1,1,1},{9,9,9})},1000);
    Check({a,Box({10,0,0},{20,10,10})},2000);
    Check({a,Box({5,5,0},{15,15,10})},1750);
    auto detail=Box({-5,-5,-5},{15,15,15});
    detail.detail=true;
    Check({detail,a},8000);
    std::vector<Brush> items{detail,a};
    auto result=Partition(items);
    assert(!result.front().detail && result.front().Size()==1000);
    auto post=Box({2,2,-90},{8,8,10});
    post.detail=a.detail=true;
    items={post,a};
    result=Partition(items);
    assert(result.size()==2 && result.front().Size()==1000);
    assert(result.back().hi[2]==0);
    a.detail=false;

    // Complementary triangular prisms share an oblique plane and bounds.
    double n=std::sqrt(0.5);
    // A rectangular seal reaching the centreline must not split either
    // wall into a butt-ended span and a detached triangular tip.
    auto horizontal=Box({-8,-8,0},{128,8,128});
    auto vertical=Box({-8,-8,0},{8,128,128});
    Plane seam{{-n,n,0},0};
    assert(horizontal.Cut(seam) && vertical.Cut(seam.Flip()));
    horizontal.wall_miter=vertical.wall_miter=true;
    assert(!Subtract(horizontal,vertical,nullptr));
    items={Box({0,0,-16},{128,128,144}),horizontal,vertical};
    result=Partition(items);
    int walls=0;
    for (const auto &wall:result) if (wall.wall_miter)
    {
        ++walls;
        assert(wall.sides.size()==6 && wall.vertices.size()==8);
        assert(std::abs(wall.Size()-136*16*128)<eps);
        assert(!wall.IsBox());
    }
    assert(walls==2);
    Pairs(result,[&](size_t i,size_t j){assert(!Subtract(result[i],result[j],nullptr));});

    Plane diagonal{{n,0,n},10*n};
    Brush left=a,right=a;
    assert(left.Cut(diagonal) && right.Cut(diagonal.Flip()));
    assert(!Subtract(left,right,nullptr));
    std::vector<Brush> pieces;
    assert(Subtract(a,left,&pieces) && pieces.size()==1);
    assert(!Subtract(left,pieces.front(),nullptr));
    assert(Subtract(right,pieces.front(),nullptr));
    assert(Subtract(a,pieces.front(),&pieces) && pieces.size()==1);
    assert(!Subtract(right,pieces.front(),nullptr));

    items={a,Box({10,0,0},{20,10,10}),Box({0,10,0},{20,20,10})};
    assert(Rejoin(items,[](Plane,Plane){return false;})==0);
    assert(Rejoin(items,[](Plane,Plane){return true;})==2);
    assert(items.size()==1 && items[0].Build() && items[0].Size()==4000);
    items={a,Box({10,1,0},{20,10,10})};
    assert(Rejoin(items,[](Plane,Plane){return true;})==0);
}
