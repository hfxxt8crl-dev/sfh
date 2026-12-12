#pragma once
#include <cstdint>
#include <vector>
#include <cassert>
namespace nge1 {
using Entity = uint32_t;
constexpr Entity kNull = 0xFFFFFFFFu;

// Sparse-set pool: dense iteration, O(1) add/remove/lookup.
template <class T> class Pool {
public:
  bool has(Entity e) const { return e < sparse_.size() && sparse_[e] != kNull; }
  T& add(Entity e, T v = {}) {
    if (e >= sparse_.size()) sparse_.resize(e + 1, kNull);
    sparse_[e] = (Entity)dense_.size(); ents_.push_back(e); dense_.push_back(v);
    return dense_.back();
  }
  T& get(Entity e) { assert(has(e)); return dense_[sparse_[e]]; }
  const T& get(Entity e) const { assert(has(e)); return dense_[sparse_[e]]; }
  void remove(Entity e) {
    if (!has(e)) return;
    Entity i = sparse_[e], last = ents_.back();
    dense_[i] = dense_.back(); ents_[i] = last; sparse_[last] = i;
    dense_.pop_back(); ents_.pop_back(); sparse_[e] = kNull;
  }
  const std::vector<Entity>& entities() const { return ents_; }
  size_t size() const { return dense_.size(); }
private:
  std::vector<Entity> sparse_, ents_; std::vector<T> dense_;
};

class Registry {
public:
  Entity create() {
    if (!free_.empty()) { Entity e = free_.back(); free_.pop_back(); return e; }
    return next_++;
  }
  void destroy(Entity e) { free_.push_back(e); }
private:
  Entity next_ = 0; std::vector<Entity> free_;
};
}
