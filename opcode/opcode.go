package opcode

import (
	"fmt"
	"io"

	"github.com/mia0x75/myparser/errors"
	"github.com/mia0x75/myparser/format"
	pkast "github.com/mia0x75/parserkit/ast"
)

// Op is opcode type.
type Op int

// List operators.
const (
	LogicAnd   Op = Op(pkast.OperatorLogicAnd)
	LeftShift  Op = Op(pkast.OperatorLeftShift)
	RightShift Op = Op(pkast.OperatorRightShift)
	LogicOr    Op = Op(pkast.OperatorLogicOr)
	GE         Op = Op(pkast.OperatorGE)
	LE         Op = Op(pkast.OperatorLE)
	EQ         Op = Op(pkast.OperatorEQ)
	NE         Op = Op(pkast.OperatorNE)
	LT         Op = Op(pkast.OperatorLT)
	GT         Op = Op(pkast.OperatorGT)
	Plus       Op = Op(pkast.OperatorPlus)
	Minus      Op = Op(pkast.OperatorMinus)
	And        Op = Op(pkast.OperatorAnd)
	Or         Op = Op(pkast.OperatorOr)
	Mod        Op = Op(pkast.OperatorMod)
	Xor        Op = Op(pkast.OperatorXor)
	Div        Op = Op(pkast.OperatorDiv)
	Mul        Op = Op(pkast.OperatorMul)
	Not        Op = Op(pkast.OperatorNot)
	BitNeg     Op = Op(pkast.OperatorBitNeg)
	IntDiv     Op = Op(pkast.OperatorIntDiv)
	LogicXor   Op = Op(pkast.OperatorLogicXor)
	NullEQ     Op = Op(pkast.OperatorNullEQ)
	In         Op = Op(pkast.OperatorIn)
	Like       Op = Op(pkast.OperatorLike)
	Case       Op = Op(pkast.OperatorCase)
	Regexp     Op = Op(pkast.OperatorRegexp)
	IsNull     Op = Op(pkast.OperatorIsNull)
	IsTruth    Op = Op(pkast.OperatorIsTruth)
	IsFalsity  Op = Op(pkast.OperatorIsFalsity)
)

// Ops maps opcode to string.
var Ops = map[Op]string{
	LogicAnd:   "and",
	LogicOr:    "or",
	LogicXor:   "xor",
	LeftShift:  "leftshift",
	RightShift: "rightshift",
	GE:         "ge",
	LE:         "le",
	EQ:         "eq",
	NE:         "ne",
	LT:         "lt",
	GT:         "gt",
	Plus:       "plus",
	Minus:      "minus",
	And:        "bitand",
	Or:         "bitor",
	Mod:        "mod",
	Xor:        "bitxor",
	Div:        "div",
	Mul:        "mul",
	Not:        "not",
	BitNeg:     "bitneg",
	IntDiv:     "intdiv",
	NullEQ:     "nulleq",
	In:         "in",
	Like:       "like",
	Case:       "case",
	Regexp:     "regexp",
	IsNull:     "isnull",
	IsTruth:    "istrue",
	IsFalsity:  "isfalse",
}

// String implements Stringer interface.
func (o Op) String() string {
	str, ok := Ops[o]
	if !ok {
		return fmt.Sprintf("Op(%d)", o)
	}

	return str
}

var opsLiteral = map[Op]string{
	LogicAnd:   " AND ",
	LogicOr:    " OR ",
	LogicXor:   " XOR ",
	LeftShift:  "<<",
	RightShift: ">>",
	GE:         ">=",
	LE:         "<=",
	EQ:         "=",
	NE:         "!=",
	LT:         "<",
	GT:         ">",
	Plus:       "+",
	Minus:      "-",
	And:        "&",
	Or:         "|",
	Mod:        "%",
	Xor:        "^",
	Div:        "/",
	Mul:        "*",
	Not:        "!",
	BitNeg:     "~",
	IntDiv:     "DIV",
	NullEQ:     "<=>",
	In:         "IN",
	Like:       "LIKE",
	Case:       "CASE",
	Regexp:     "REGEXP",
	IsNull:     "IS NULL",
	IsTruth:    "IS TRUE",
	IsFalsity:  "IS FALSE",
}

// Format the ExprNode into a Writer.
func (o Op) Format(w io.Writer) {
	if literal, ok := opsLiteral[o]; ok {
		_, _ = io.WriteString(w, literal)
		return
	}
	_, _ = fmt.Fprint(w, o.String())
}

// Restore the Op into a Writer
func (o Op) Restore(ctx *format.RestoreCtx) error {
	if v, ok := opsLiteral[o]; ok {
		ctx.WriteKeyword(v)
		return ctx.Err()
	}
	return errors.Errorf("Invalid opcode type %d during restoring AST to SQL text", o)
}
