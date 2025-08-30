# Here, we want to find the top K heavy hitters in a stream -- the K most frequent
# My trivial-ass approach is to try and use a variant of LRU for this purpose!

# if an element came up recently, lets believe it will come up again ; if it came up much earlier, eject
require(dplyr)

set.seed(10101)

set_data_params <- function() {
    N <<- 200000
    K <<- 10
    maxval <<- 100
}

gen_data_stream <- function(N) {

# for simplicity, get distinct elements
    data_stream <- sample(maxval, N, replace = T) # to ensure multiples exist!
    return(data_stream)

}

gen_data_stream_counts <- function(data_stream) {

    data_stream_t <- tibble(val = data_stream)

    # counts
    data_stream_t_counts <- data_stream_t %>%
    group_by(val) %>%
    summarise(n = n()) %>%
    arrange(desc(n))
  
    return(data_stream_t_counts)
}

compute_heavy_hitters <- function(data_stream, N, K) {

    reservoir <- numeric(length = K)
    reservoir_position <- numeric(length = K)
    valcount <- numeric(length = K)

    # first element is always added
    reservoir[1] <- data_stream[1]
    reservoir_position[1] <- 1 
    valcount[1] <- 1

    for (i in 2:N) {
  
        #proba <- (N - i) / N
# first, we fill up the reservoir with K distinct elements 

        if ((0 %in% reservoir)) {
            if (!(data_stream[i] %in% reservoir)) {
        # this is an element the reservoir presently does not have, add it
                current_nonzero_length <- length(reservoir[reservoir != 0])
            
                reservoir[current_nonzero_length+1] <- data_stream[i]
                reservoir_position[current_nonzero_length+1] <- i
                valcount[current_nonzero_length+1] <- 1
        } else {
        # reservoir has this element, simply update its position value
                ele_pos <- which(reservoir == data_stream[i])
                reservoir_position[ele_pos] <- i # updated position 
                valcount[ele_pos] <- valcount[ele_pos] + 1 # add 1 to the count of that element
        }
        } else {
        # we have K elements in the reservoir 

            if (!(data_stream[i] %in% reservoir)) {
          
                min_valcount <- min(valcount)   
      #   if (runif(1, 0, 1) <= proba && min_valcount == 1) { 
               # if (min_valcount == 1) {
        # if not in reservoir - choose element with min valcount ; if ties, break randomly
                    min_valcount_pos <- which(valcount == min_valcount)
            
            # break ties randomly
                    if (length(min_valcount_pos) > 1) {
                    ejection_pos <- sample(min_valcount_pos, 1, replace = F)
              #ejection_pos <- which(reservoir_position == min(res_pos))
                } else {
                    ejection_pos <- min_valcount_pos
                }
            
                # how about we stll only eject with a prob that depends on last reservoir pos for this item
                proba <- min(((i - reservoir_position[ejection_pos]) / i), ((N-i)/N))
                
                if (runif(1, 0, 1) <= proba) {
                  reservoir[ejection_pos] <- data_stream[i]
                  reservoir_position[ejection_pos] <- i
                  valcount[ejection_pos] <- 1
                } # eject
               # } # check if min of valcount is 1 ; else do not kick out
                
            } else {
        # the reservoir is full and element exists, simply update its position
                ele_pos <- which(reservoir == data_stream[i])
                reservoir_position[ele_pos] <- i # updated position 
                valcount[ele_pos] <- valcount[ele_pos] + 1 # add 1 to the count of that element
            }
        }
    
#        cat("i = ", i, "\n")
#        cat(reservoir, "\n")
#        cat(valcount, "\n")
#        cat(reservoir_position, "\n")
#        cat("\n")
    
    } # loop over stream of elements
  
    final_list <- list(reservoir = reservoir, reservoir_position = reservoir_position,
                       valcount = valcount)
      
}

# Main code !

set_data_params()

data_stream <- gen_data_stream(N)

data_stream_t_counts <- gen_data_stream_counts(data_stream)

# shuffle for fun
data_stream <- sample(data_stream, N, replace = F)

heavy_hitters <- compute_heavy_hitters(data_stream, N, K)

reservoir <- heavy_hitters$reservoir
reservoir_position <- heavy_hitters$reservoir_position
valcount <- heavy_hitters$valcount

# output
cat("Top ", K, "heavy hitters are : ", reservoir, "\n")

# A test
# Run this 10 times

# pseudo hash table for counts

hashtable_t <- tibble(
  val = c(1:maxval),
  count_val = rep(0, maxval)
)

for (ctr in 1:1000) {
  data_stream <- sample(data_stream, N, replace = F) # keep shuffling the vector each time round 
  heavy_hitters <- compute_heavy_hitters(data_stream, N, K)
  reservoir <- heavy_hitters$reservoir
  
  hashtable_t[reservoir, 2] <- hashtable_t[reservoir, 2] + 1
#  cat(reservoir, "\n")
  
}

hashtable_t <- hashtable_t %>%
  arrange(desc(count_val)) %>%
  rename(n = count_val) 

# How many of the top-K match?

predicted_top_K <- unlist(hashtable_t[1:K, 1])
actual_top_K <- unlist(data_stream_t_counts[1:K, 1])

common_top_K <- intersect(predicted_top_K, actual_top_K)

percent_common_top_K <- length(common_top_K) / K

cat("predicted top K :", predicted_top_K, "\n")
cat("actual top K : ", actual_top_K, "\n")

cat("common top K :", common_top_K, "\n")
cat("percent common : ", percent_common_top_K, "\n")






