# find top K in a stream of numbers #
# note : code below assumes distinct elements but note that unless a repeated element is the minimum element
# of the reservoir and needs to be replaced by an element of the stream, the code below will work

maxval <- 10000
N <- 50
# for simplicity, get distinct elements
data_stream <- sample(maxval, N, replace = F)

K <- 10 # want to find top K elements by value in the stream

# actual top K
actual_top_K <- sort(data_stream, decreasing = T)[1:K]

# this is fine since distinct elements gotten
reservoir <- data_stream[1:K]

for (i in (K+1):N) {
  
  min_res <- min(reservoir)
  if (data_stream[i] < min_res) {
    
  } else {
    # it replaces the minimum value at present as clearly that value cannot be the top K ever
   
    reservoir[which(reservoir == min_res)] <- data_stream[i] 
  }
  
}

reservoir <- sort(reservoir, decreasing = T)
cat("Actual top ", K, " are : ", actual_top_K, "\n")
cat("Top ", K, "elements are : ", reservoir, "\n")


