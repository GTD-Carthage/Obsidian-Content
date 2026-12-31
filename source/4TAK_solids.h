#pragma once

#include <algorithm>
#include <array>
#include <cmath>
#include <numeric>
#include <map>
#include <string>
#include <vector>

namespace Tak4::Solids
{
using Point = std::array<double, 3>;
constexpr double eps = 1e-6;

inline Point Cross(Point a, Point b)
{
    return {a[1]*b[2]-a[2]*b[1], a[2]*b[0]-a[0]*b[2], a[0]*b[1]-a[1]*b[0]};
}

inline double Dot(Point a, Point b)
{
    return a[0]*b[0]+a[1]*b[1]+a[2]*b[2];
}

inline Point Delta(Point a, Point b)
{
    return {a[0]-b[0], a[1]-b[1], a[2]-b[2]};
}

struct Plane
{
    Point n;
    double d;
    size_t geometry = 0, material = 0;
    bool reversed = false;
    double Distance(Point p) const { return Dot(n,p)-d; }
    Plane Flip() const { return {{-n[0],-n[1],-n[2]}, -d, geometry, material, !reversed}; }
};

struct Brush
{
    std::vector<Plane> sides;
    std::vector<Point> vertices;
    Point lo{}, hi{};
    bool detail = false;
    bool roof_fill = false;
    bool wall_miter = false;
    std::vector<std::string> sources;

    double Size() const { return (hi[0]-lo[0])*(hi[1]-lo[1])*(hi[2]-lo[2]); }
    double Thickness() const { return std::min({hi[0]-lo[0], hi[1]-lo[1], hi[2]-lo[2]}); }
    bool IsBox() const
    {
        return sides.size()==6 && std::all_of(sides.begin(),sides.end(),[](const Plane &s){
            return std::count(s.n.begin(),s.n.end(),0.0)==2;
        });
    }

    // Recover actual vertices, dropping planes reduced to an edge or point
    // by a cut. The three points in a .map side only define its plane.
    bool Build()
    {
        vertices.clear();
        lo = {1e30,1e30,1e30};
        hi = {-1e30,-1e30,-1e30};
        for (size_t i=0; i<sides.size(); ++i)
        for (size_t j=i+1; j<sides.size(); ++j)
        for (size_t k=j+1; k<sides.size(); ++k)
        {
            const auto &a=sides[i], &b=sides[j], &c=sides[k];
            Point x=Cross(b.n,c.n), y=Cross(c.n,a.n), z=Cross(a.n,b.n);
            double det=Dot(a.n,x);
            if (std::abs(det)<1e-10) continue;
            Point p;
            for (int t=0; t<3; ++t) p[t]=(a.d*x[t]+b.d*y[t]+c.d*z[t])/det;
            if (std::any_of(sides.begin(),sides.end(),[&](const Plane &s){return s.Distance(p)>eps;}))
                continue;
            if (std::any_of(vertices.begin(),vertices.end(),[&](Point q){
                Point v=Delta(p,q); return Dot(v,v)<eps*eps;
            })) continue;
            vertices.push_back(p);
            for (int t=0; t<3; ++t)
            {
                lo[t]=std::min(lo[t],p[t]);
                hi[t]=std::max(hi[t],p[t]);
            }
        }
        if (vertices.size()<4) return false;
        sides.erase(std::remove_if(sides.begin(),sides.end(),[&](const Plane &s){
            return std::count_if(vertices.begin(),vertices.end(),[&](Point p){
                return std::abs(s.Distance(p))<=eps;
            })<3;
        }),sides.end());
        return sides.size()>=4 && Size()>0;
    }

    bool BoundsOverlap(const Brush &b) const
    {
        for (int t=0;t<3;++t)
            if (hi[t]<=b.lo[t]+eps || b.hi[t]<=lo[t]+eps) return false;
        return true;
    }

    bool Separated(const Brush &b) const
    {
        for (const auto &s:sides)
            if (std::none_of(b.vertices.begin(),b.vertices.end(),[&](Point p){return s.Distance(p)<-eps;}))
                return true;
        return false;
    }

    // -1 inside, 0 outside (including tangency), 1 straddling.
    int Classify(const Plane &s) const
    {
        bool inside=false, outside=false;
        for (Point p:vertices)
        {
            double d=s.Distance(p);
            inside |= d < -eps;
            outside |= d > eps;
        }
        return !inside ? 0 : outside ? 1 : -1;
    }

    bool Cut(Plane s)
    {
        // A cut is internal. Use this solid's closest facing material,
        // never the cutter's contents, light or sky flags.
        s.material=std::max_element(sides.begin(),sides.end(),[&](const Plane &a,const Plane &b){
            return Dot(a.n,s.n)<Dot(b.n,s.n);
        })->material;
        sides.push_back(s);
        return Build();
    }
};

// Subtract a convex cutter by peeling off one outside piece per plane.
// Commit only if a positive-volume core survives every plane: skew
// disjoint prisms can pass both sets of face-normal tests.
inline bool Subtract(const Brush &a, const Brush &b, std::vector<Brush> *out)
{
    if (!a.BoundsOverlap(b) || a.Separated(b) || b.Separated(a)) return false;
    Brush core=a;
    std::vector<Brush> pieces;
    for (const auto &s:b.sides)
    {
        int side=core.Classify(s);
        if (!side) return false;
        if (side<0) continue;
        if (out)
        {
            pieces.push_back(core);
            if (!pieces.back().Cut(s.Flip())) return false;
        }
        if (!core.Cut(s)) return false;
    }
    if (out) out->swap(pieces);
    return true;
}

// Sweep X for candidate pairs. A strict bounds test rejects shared
// boundaries, including the opposite faces of adjoining solids.
template<class Visit>
void Pairs(const std::vector<Brush> &items, Visit visit)
{
    std::vector<size_t> ids(items.size());
    std::iota(ids.begin(),ids.end(),0);
    std::stable_sort(ids.begin(),ids.end(),[&](size_t a,size_t b){return items[a].lo[0]<items[b].lo[0];});
    for (size_t i=0;i<ids.size();++i)
    for (size_t j=i+1;j<ids.size();++j)
    {
        const Brush &a=items[ids[i]], &b=items[ids[j]];
        if (b.lo[0]>=a.hi[0]-eps) break;
        if (a.BoundsOverlap(b)) visit(std::min(ids[i],ids[j]),std::max(ids[i],ids[j]));
    }
}

inline std::vector<Brush> Partition(std::vector<Brush> &items)
{
    // Preserve BSP sealing: detail must never carve structural brushes.
    // Keep large spans intact, using canonical input order to break ties.
    std::stable_sort(items.begin(),items.end(),[](const Brush &a,const Brush &b){
        if (a.detail!=b.detail) return !a.detail;
        // Keep both halves of the joint intact. Subtracting a rectangular
        // void seal first can slice the projecting tip off one wall.
        if (a.wall_miter!=b.wall_miter) return a.wall_miter;
        if (a.roof_fill!=b.roof_fill) return !a.roof_fill;
        // Keep rectangular walls intact where irregular terrain meets a
        // corner. A diagonal cutter can leave a narrow wedge in the wall.
        if (!a.detail && a.IsBox()!=b.IsBox()) return a.IsBox();
        // Keep collars and trim intact. Cutting a thick collar around
        // a long thin lamp or post leaves a ring of tiny strips.
        if (a.detail && a.Thickness()!=b.Thickness()) return a.Thickness()>b.Thickness();
        return a.Size()>b.Size();
    });
    std::vector<std::vector<size_t>> cutters(items.size());
    Pairs(items,[&](size_t a,size_t b){cutters[b].push_back(a);});
    std::vector<Brush> result;
    for (size_t i=0;i<items.size();++i)
    {
        std::sort(cutters[i].begin(),cutters[i].end());
        std::vector<Brush> rest{items[i]};
        for (size_t j:cutters[i])
        {
            // Earlier originals have the same union as their fragments.
            // Using originals avoids extending artificial seams.
            for (size_t k=rest.size();k>0;--k)
            {
                std::vector<Brush> fragments;
                if (!Subtract(rest[k-1],items[j],&fragments)) continue;
                rest.erase(rest.begin()+k-1);
                for (auto &piece:fragments) rest.push_back(std::move(piece));
            }
            if (rest.empty()) break;
        }
        for (auto &piece:rest) result.push_back(std::move(piece));
    }
    return result;
}

// Subtraction can leave adjacent boxes even when the original brushes
// couldn't be combined. Join only across a complete rectangular face.
// The two end caps survive; the four continuing surfaces must tile exactly.
template<class SameSurface>
size_t Rejoin(std::vector<Brush> &items, SameSurface same)
{
    const size_t initial=items.size();
    std::vector<bool> dead(initial);
    std::vector<std::array<size_t,6>> faces(initial);
    std::vector<size_t> boxes;
    for (size_t i=0;i<initial;++i)
    {
        if (items[i].sides.size()!=6) continue;
        unsigned mask=0;
        for (size_t j=0;j<6;++j)
        {
            const auto &n=items[i].sides[j].n;
            for (int k=0;k<3;++k)
                if (std::abs(n[k])==1 && n[(k+1)%3]==0 && n[(k+2)%3]==0)
                {
                    int slot=2*k+(n[k]>0);
                    faces[i][slot]=j;
                    mask |= 1u<<slot;
                }
        }
        if (mask==63) boxes.push_back(i);
    }
    bool changed;
    do
    {
        changed=false;
        for (int axis=0;axis<3;++axis)
        {
            const int u=(axis+1)%3, v=(axis+2)%3;
            std::map<std::array<double,5>,size_t> ends;
            std::stable_sort(boxes.begin(),boxes.end(),[&](size_t a,size_t b){
                return items[a].lo[axis]<items[b].lo[axis];
            });
            for (size_t i:boxes)
            {
                if (dead[i]) continue;
                const auto &b=items[i];
                std::array<double,5> key{b.lo[u],b.hi[u],b.lo[v],b.hi[v],b.lo[axis]};
                auto prev=ends.find(key);
                key[4]=b.hi[axis];
                ends[key]=i;
                if (prev==ends.end()) continue;
                const size_t j=prev->second;
                auto &a=items[j];
                if (a.detail!=b.detail || b.hi[axis]-a.lo[axis]>1024) continue;
                bool compatible=true;
                for (int f=0;f<6;++f)
                    if (f/2!=axis && !same(a.sides[faces[j][f]],b.sides[faces[i][f]]))
                        compatible=false;
                if (!compatible) continue;
                for (const auto &source:b.sources)
                    if (std::find(a.sources.begin(),a.sources.end(),source)==a.sources.end())
                        a.sources.push_back(source);
                const int cap=2*axis+1;
                a.sides[faces[j][cap]]=b.sides[faces[i][cap]];
                for (auto &p:a.vertices) if (p[axis]==a.hi[axis]) p[axis]=b.hi[axis];
                a.hi[axis]=b.hi[axis];
                ends[key]=j;
                dead[i]=changed=true;
            }
        }
    } while (changed);
    size_t dst=0;
    for (size_t i=0;i<initial;++i)
        if (!dead[i])
        {
            if (dst!=i) items[dst]=std::move(items[i]);
            ++dst;
        }
    items.resize(dst);
    return initial-dst;
}
} // namespace Tak4::Solids
