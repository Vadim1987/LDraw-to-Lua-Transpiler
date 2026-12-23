-- Rotation matrices and their quaternions. A matrix is nine
-- entries, row by row, as in a Type 1 line.

-- Dot product of rows i and j of the matrix.

local function row_dot(m, i, j)
  local r, s = 3 * i - 3, 3 * j - 3
  return m[r + 1] * m[s + 1] + m[r + 2] * m[s + 2]
    + m[r + 3] * m[s + 3]
end

-- The determinant of the matrix.

local function determinant(m)
  return m[1] * (m[5] * m[9] - m[6] * m[8])
    + m[2] * (m[6] * m[7] - m[4] * m[9])
    + m[3] * (m[4] * m[8] - m[5] * m[7])
end

-- A matrix is orthonormal if its rows are unit vectors at right
-- angles to each other.

local function is_orthonormal(m)
  for i = 1, 3 do
    for j = i, 3 do
      local expected = i == j and 1 or 0
      if not approx_eq(row_dot(m, i, j), expected) then
        return false
      end
    end
  end
  return true
end

-- A rotation is orthonormal and does not mirror: its
-- determinant is 1, and not -1.

function is_rotation(m)
  return is_orthonormal(m) and 0 < determinant(m)
end

-- The matrix of a rotation by the unit quaternion w, x, y, z
-- holds the products of its parts. These are four times the
-- products of each part with w, x, y and z, so each row is the
-- quaternion times one of its own parts.

local function product_rows(m)
  local a, b, c, d, e, f, g, h, i = unpack(m)
  return {
    { 1 + a + e + i, h - f, c - g, d - b },
    { h - f, 1 + a - e - i, b + d, c + g },
    { c - g, b + d, 1 - a + e - i, f + h },
    { d - b, c + g, f + h, 1 - a - e + i }
  }
end

-- The row of the part that is the biggest: the others may be
-- all zeros. The square of each part is on the diagonal.

local function biggest_row(rows)
  local best = 1
  for k = 2, 4 do
    if rows[best][best] < rows[k][k] then
      best = k
    end
  end
  return rows[best]
end

-- The imaginary part x, y, z of the unit quaternion of a
-- rotation. Of the two quaternions of the rotation, q and -q,
-- it is of the one whose real part is not negative.

function rotation_quaternion(m)
  local w, x, y, z = unpack(biggest_row(product_rows(m)))
  local scale = 1 / math.sqrt(w * w + x * x + y * y + z * z)
  if w < 0 then
    scale = -scale
  end
  return x * scale, y * scale, z * scale
end
